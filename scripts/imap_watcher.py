#!/usr/bin/env python3
"""
imap_watcher.py — Monitor Zoho inbox for production deployment approval emails.

When an email FROM the authorized address contains the deploy codephrase
(e.g. "DEPLOY PROD 42"), calls the Jenkins API to approve the pending
input step for that build number.

Environment variables (can be loaded from .env):
    ZOHO_USER         — Zoho email address (IMAP username)
    ZOHO_PASSWORD     — Zoho app password
    NOTIFY_EMAIL      — authorized sender (only emails FROM this address are trusted)
    JENKINS_URL       — default: http://localhost:8080
    JENKINS_USER      — Jenkins username for API calls
    JENKINS_TOKEN     — Jenkins API token (not password)
    JENKINS_JOB       — Jenkins job name, default: pixelpod
    DEPLOY_CODEPHRASE — keyword phrase, default: DEPLOY PROD
    POLL_INTERVAL     — seconds between IMAP checks, default: 60
"""

import imaplib
import email
import os
import re
import time
import logging
import urllib.request
import urllib.error
import base64
from pathlib import Path

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [imap-watcher] %(levelname)s: %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
log = logging.getLogger(__name__)

# ── Config ────────────────────────────────────────────────────────────────────

# Load .env from server/ if it exists
_env_path = Path(__file__).parent.parent / "server" / ".env"
if _env_path.exists():
    for line in _env_path.read_text().splitlines():
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            k, v = line.split("=", 1)
            os.environ.setdefault(k.strip(), v.strip())

ZOHO_USER    = os.environ["ZOHO_USER"]
ZOHO_PASS    = os.environ["ZOHO_PASSWORD"]
NOTIFY_EMAIL = os.environ["NOTIFY_EMAIL"]
JENKINS_URL  = os.getenv("JENKINS_URL", "http://localhost:8080")
JENKINS_USER = os.getenv("JENKINS_USER", "admin")
JENKINS_TOKEN = os.environ["JENKINS_TOKEN"]
JENKINS_JOB  = os.getenv("JENKINS_JOB", "pixelpod")
CODEPHRASE   = os.getenv("DEPLOY_CODEPHRASE", "DEPLOY PROD")
POLL_INTERVAL = int(os.getenv("POLL_INTERVAL", "60"))

IMAP_HOST = "imap.zoho.com"
IMAP_PORT = 993

# ── IMAP helpers ─────────────────────────────────────────────────────────────

def _connect() -> imaplib.IMAP4_SSL:
    conn = imaplib.IMAP4_SSL(IMAP_HOST, IMAP_PORT)
    conn.login(ZOHO_USER, ZOHO_PASS)
    conn.select("INBOX")
    return conn


def _get_unread_messages(conn: imaplib.IMAP4_SSL) -> list[tuple[bytes, email.message.Message]]:
    _, data = conn.search(None, "UNSEEN")
    msgs = []
    for num in data[0].split():
        _, raw = conn.fetch(num, "(RFC822)")
        msg = email.message_from_bytes(raw[0][1])
        msgs.append((num, msg))
    return msgs


def _mark_seen(conn: imaplib.IMAP4_SSL, num: bytes) -> None:
    conn.store(num, "+FLAGS", "\\Seen")


def _get_body(msg: email.message.Message) -> str:
    """Extract plain-text body from a (potentially multipart) email."""
    if msg.is_multipart():
        for part in msg.walk():
            if part.get_content_type() == "text/plain":
                payload = part.get_payload(decode=True)
                return payload.decode(part.get_content_charset() or "utf-8", errors="replace")
    else:
        payload = msg.get_payload(decode=True)
        if payload:
            return payload.decode(msg.get_content_charset() or "utf-8", errors="replace")
    return ""

# ── Jenkins API helpers ──────────────────────────────────────────────────────

def _jenkins_auth_header() -> str:
    creds = f"{JENKINS_USER}:{JENKINS_TOKEN}".encode()
    return "Basic " + base64.b64encode(creds).decode()


def _get_pending_input_id(build_number: int) -> str | None:
    """Return the pending input step ID for a build, or None if not waiting."""
    url = f"{JENKINS_URL}/job/{JENKINS_JOB}/{build_number}/wfapi/describe"
    req = urllib.request.Request(url, headers={"Authorization": _jenkins_auth_header()})
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            import json
            data = json.loads(resp.read())
            for stage in data.get("stages", []):
                if stage.get("status") == "PAUSED_PENDING_INPUT":
                    # Input step ID is in the stage's input description
                    return stage.get("id")
    except urllib.error.HTTPError as e:
        if e.code == 404:
            log.warning("Build #%d not found in Jenkins", build_number)
        else:
            log.error("Jenkins wfapi error: %s", e)
    except Exception as e:
        log.error("Error querying Jenkins: %s", e)
    return None


def _approve_input(build_number: int, input_id: str) -> bool:
    """POST to Jenkins to approve the pending input step."""
    url = f"{JENKINS_URL}/job/{JENKINS_JOB}/{build_number}/input/{input_id}/proceedEmpty"
    req = urllib.request.Request(
        url,
        data=b"",
        method="POST",
        headers={
            "Authorization": _jenkins_auth_header(),
            "Content-Type": "application/x-www-form-urlencoded",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            log.info("Jenkins returned %d for approval of build #%d", resp.status, build_number)
            return True
    except urllib.error.HTTPError as e:
        log.error("Jenkins approval failed: HTTP %d — %s", e.code, e.reason)
    except Exception as e:
        log.error("Error approving build: %s", e)
    return False

# ── Main loop ─────────────────────────────────────────────────────────────────

def _process_message(num: bytes, msg: email.message.Message, conn: imaplib.IMAP4_SSL) -> None:
    sender = email.utils.parseaddr(msg.get("From", ""))[1].lower()
    authorized = NOTIFY_EMAIL.lower()

    if sender != authorized:
        log.debug("Ignoring email from %s (not authorized)", sender)
        return

    body = _get_body(msg)
    subject = msg.get("Subject", "")
    text = f"{subject}\n{body}"

    # Match: DEPLOY PROD <number>
    pattern = re.compile(
        re.escape(CODEPHRASE) + r"\s+(\d+)",
        re.IGNORECASE,
    )
    match = pattern.search(text)
    if not match:
        return

    build_number = int(match.group(1))
    log.info("Found deploy codephrase for build #%d from %s", build_number, sender)
    _mark_seen(conn, num)

    input_id = _get_pending_input_id(build_number)
    if not input_id:
        log.warning("Build #%d has no pending input step — may have already been approved or timed out", build_number)
        return

    if _approve_input(build_number, input_id):
        log.info("✅ Production deploy approved for build #%d", build_number)
    else:
        log.error("❌ Failed to approve production deploy for build #%d", build_number)


def main() -> None:
    log.info("Starting PixelPod IMAP watcher")
    log.info("  IMAP: %s@%s", ZOHO_USER, IMAP_HOST)
    log.info("  Authorized sender: %s", NOTIFY_EMAIL)
    log.info("  Codephrase: '%s <build-number>'", CODEPHRASE)
    log.info("  Poll interval: %ds", POLL_INTERVAL)

    while True:
        try:
            conn = _connect()
            msgs = _get_unread_messages(conn)
            if msgs:
                log.info("Checking %d unread message(s)", len(msgs))
                for num, msg in msgs:
                    _process_message(num, msg, conn)
            conn.logout()
        except imaplib.IMAP4.error as e:
            log.error("IMAP error: %s — retrying in %ds", e, POLL_INTERVAL)
        except Exception as e:
            log.error("Unexpected error: %s — retrying in %ds", e, POLL_INTERVAL)

        time.sleep(POLL_INTERVAL)


if __name__ == "__main__":
    main()
