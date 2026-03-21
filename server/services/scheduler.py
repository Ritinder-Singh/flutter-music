"""
APScheduler-based nightly auto-sync for linked playlists.
Runs inside the FastAPI process — no separate worker needed.
"""

import json
import logging
import os
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Optional

from apscheduler.schedulers.asyncio import AsyncIOScheduler
from apscheduler.triggers.cron import CronTrigger

from models.linked_playlist import LinkedPlaylist

logger = logging.getLogger(__name__)

DATA_PATH = os.getenv("DATA_PATH", os.path.expanduser("~/.pixelpod"))
LINKED_PLAYLISTS_PATH = Path(DATA_PATH) / "linked_playlists.json"

_scheduler: Optional[AsyncIOScheduler] = None


def _get_scheduler() -> AsyncIOScheduler:
    global _scheduler
    if _scheduler is None:
        _scheduler = AsyncIOScheduler()
    return _scheduler


# ── Persistence ───────────────────────────────────────────────────────────────

def load_linked_playlists() -> list[LinkedPlaylist]:
    Path(DATA_PATH).mkdir(parents=True, exist_ok=True)
    if not LINKED_PLAYLISTS_PATH.exists():
        return []
    try:
        data = json.loads(LINKED_PLAYLISTS_PATH.read_text())
        return [LinkedPlaylist(**item) for item in data]
    except Exception:
        return []


def save_linked_playlists(playlists: list[LinkedPlaylist]) -> None:
    Path(DATA_PATH).mkdir(parents=True, exist_ok=True)
    LINKED_PLAYLISTS_PATH.write_text(
        json.dumps([pl.model_dump(mode="json") for pl in playlists], default=str)
    )


def add_linked_playlist(
    source_url: str,
    service: str,
    pixelpod_playlist_id: str,
    playlist_name: str,
    schedule: str = "nightly",
) -> LinkedPlaylist:
    pl = LinkedPlaylist(
        id=str(uuid.uuid4()),
        source_url=source_url,
        service=service,
        pixelpod_playlist_id=pixelpod_playlist_id,
        playlist_name=playlist_name,
        schedule=schedule,
        created_at=datetime.now(timezone.utc),
    )
    playlists = load_linked_playlists()
    playlists.append(pl)
    save_linked_playlists(playlists)
    _register_job(pl)
    return pl


def remove_linked_playlist(pl_id: str) -> bool:
    playlists = load_linked_playlists()
    remaining = [p for p in playlists if p.id != pl_id]
    if len(remaining) == len(playlists):
        return False
    save_linked_playlists(remaining)
    sched = _get_scheduler()
    job_id = f"linked_playlist_{pl_id}"
    if sched.get_job(job_id):
        sched.remove_job(job_id)
    return True


# ── Job registration ──────────────────────────────────────────────────────────

async def _sync_linked_playlist(playlist: LinkedPlaylist) -> None:
    from services.importer import create_import_job  # avoid circular import at module load

    logger.info("Auto-syncing linked playlist '%s'", playlist.playlist_name)
    try:
        await create_import_job(playlist.source_url)
        playlists = load_linked_playlists()
        for pl in playlists:
            if pl.id == playlist.id:
                pl.last_synced_at = datetime.now(timezone.utc)
        save_linked_playlists(playlists)
    except Exception as exc:
        logger.error("Auto-sync failed for '%s': %s", playlist.playlist_name, exc)


def _register_job(pl: LinkedPlaylist) -> None:
    sched = _get_scheduler()
    if pl.schedule == "manual":
        return
    trigger = CronTrigger(hour=3, minute=0) if pl.schedule == "nightly" else CronTrigger(day_of_week="sun", hour=3)
    sched.add_job(
        _sync_linked_playlist,
        trigger=trigger,
        id=f"linked_playlist_{pl.id}",
        kwargs={"playlist": pl},
        replace_existing=True,
    )


def start_scheduler() -> None:
    sched = _get_scheduler()
    # Re-register all persisted linked playlist jobs
    for pl in load_linked_playlists():
        _register_job(pl)
    if not sched.running:
        sched.start()
    logger.info("APScheduler started")


def stop_scheduler() -> None:
    sched = _get_scheduler()
    if sched.running:
        sched.shutdown(wait=False)
