"""
Metadata retagger — writes proper title/artist/album/year/art to library files.

Sources used in priority order:
  1. Spotify metadata from the import queue  (title, artist, ISRC — most accurate)
  2. MusicBrainz ISRC lookup                 (exact match when ISRC known)
  3. MusicBrainz text search                 (parsed YouTube title + Spotify title)
  4. YouTube title parsing only              (fallback, no network needed)

Album art is fetched from Cover Art Archive (free, no auth required).
MusicBrainz rate limit: 1 request/second (required by their TOS).
"""

import asyncio
import json
import os
import re
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Optional

import httpx
import mutagen
from mutagen.id3 import APIC, ID3, ID3NoHeaderError
from mutagen.mp4 import MP4, MP4Cover

from services.scanner import get_library, invalidate_cache

LIBRARY_PATH = os.getenv("LIBRARY_PATH", os.path.expanduser("~/Music"))
DATA_PATH = os.getenv("DATA_PATH", os.path.expanduser("~/.pixelpod"))

MB_BASE = "https://musicbrainz.org/ws/2"
CAA_BASE = "https://coverartarchive.org"
MB_HEADERS = {"User-Agent": "PixelPod/0.2.0 (contact: pixelpod-app)"}
MB_RATE = 1.1  # seconds between requests


# ── Progress tracking ─────────────────────────────────────────────────────────

@dataclass
class RetagStatus:
    status: str = "idle"   # idle | running | completed | error
    total: int = 0
    processed: int = 0
    current_track: str = ""
    updated: int = 0
    failed: int = 0

    @property
    def progress_pct(self) -> float:
        return round(self.processed / self.total * 100, 1) if self.total else 0.0


_status = RetagStatus()


def get_retag_status() -> RetagStatus:
    return _status


# ── MusicBrainz helpers ───────────────────────────────────────────────────────

_last_mb_request = 0.0


async def _mb_get(path: str, params: dict | None = None) -> Optional[dict]:
    global _last_mb_request
    wait = MB_RATE - (time.time() - _last_mb_request)
    if wait > 0:
        await asyncio.sleep(wait)
    try:
        async with httpx.AsyncClient() as client:
            resp = await client.get(
                f"{MB_BASE}{path}",
                params={**(params or {}), "fmt": "json"},
                headers=MB_HEADERS,
                timeout=10,
            )
            _last_mb_request = time.time()
            if resp.status_code == 200:
                return resp.json()
    except Exception:
        pass
    return None


def _extract_mb(rec: dict) -> dict:
    title = rec.get("title", "")
    artist = "".join(
        (ac.get("name") or ac.get("artist", {}).get("name", "")) + ac.get("joinphrase", "")
        for ac in rec.get("artist-credit", [])
    ).strip()

    album = release_mbid = ""
    year = None
    for rel in rec.get("releases", []):
        album = rel.get("title", "")
        release_mbid = rel.get("id", "")
        try:
            year = int(rel.get("date", "")[:4])
        except (ValueError, TypeError):
            pass
        break  # use the first release

    return {"title": title, "artist": artist, "album": album,
            "year": year, "release_mbid": release_mbid}


async def _lookup_isrc(isrc: str) -> Optional[dict]:
    data = await _mb_get(f"/isrc/{isrc}", {"inc": "releases artists"})
    recs = (data or {}).get("recordings", [])
    return _extract_mb(recs[0]) if recs else None


async def _lookup_text(title: str, artist: str) -> Optional[dict]:
    query = f'recording:"{title}"'
    if artist and artist not in ("Unknown Artist", ""):
        query += f' AND artist:"{artist}"'
    data = await _mb_get("/recording", {"query": query, "limit": 1, "inc": "releases artists"})
    recs = (data or {}).get("recordings", [])
    return _extract_mb(recs[0]) if recs else None


async def _fetch_art(release_mbid: str) -> Optional[bytes]:
    if not release_mbid:
        return None
    try:
        async with httpx.AsyncClient(follow_redirects=True) as client:
            resp = await client.get(
                f"{CAA_BASE}/release/{release_mbid}/front",
                headers=MB_HEADERS,
                timeout=15,
            )
            ct = resp.headers.get("content-type", "")
            if resp.status_code == 200 and ct.startswith("image/"):
                return resp.content
    except Exception:
        pass
    return None


# ── YouTube title parser ──────────────────────────────────────────────────────

_DESC = re.compile(
    r"\s*\((?:Full\s*(?:Video|Song|Audio)?|Official\s*(?:Video|Audio|Music\s*Video)?|"
    r"Lyric(?:al)?\s*(?:Video)?|Audio\s*(?:Song)?|Video\s*Song|HD|4K|"
    r"From\s+[^)]+|feat[.\s][^)]*)\)[^)]*",
    re.IGNORECASE,
)
_NOISE = re.compile(
    r"^(?:Latest|New|Full|Official|Hindi|Punjabi|Songs?|Music)\s+", re.IGNORECASE
)
_STANDALONE = re.compile(r"\b(LYRICAL|LYRICS|AUDIO|VIDEO|FULL)\b", re.IGNORECASE)


def _parse_yt_title(yt: str) -> tuple[str, str]:
    """Return (clean_title, artist) from a YouTube music video title."""
    text = yt.replace("｜", "|").replace("\uff5c", "|")
    parts = [p.strip() for p in text.split("|")]
    first = parts[0]

    paren = first.find("(")
    if paren > 0:
        raw_title = first[:paren].strip().strip("'\"''""\u2018\u2019\u201c\u201d")
        after = _DESC.sub("", first).strip()
        candidate = after[len(raw_title):].strip(" -|") if after.lower().startswith(raw_title.lower()) else ""
        if not candidate or _NOISE.match(candidate):
            candidate = next((p for p in parts[1:] if not _NOISE.match(p)), "")
    else:
        words = first.split()
        while words and _STANDALONE.match(words[-1]):
            words.pop()
        raw_title = " ".join(words).strip("'\"''""\u2018\u2019\u201c\u201d")
        candidate = next((p for p in parts[1:] if not _NOISE.match(p)), "")

    # Normalise "Ft." → "feat." in artist
    candidate = re.sub(r"\s+Ft\.?\s+", " feat. ", candidate, flags=re.IGNORECASE)
    candidate = re.sub(r"\([^)]*\)", "", candidate).strip()

    return (raw_title.strip() or yt), (candidate.strip() or "Unknown Artist")


# ── Tag writer ────────────────────────────────────────────────────────────────

def _write_tags(path: str, meta: dict, art: Optional[bytes]) -> bool:
    try:
        easy = mutagen.File(path, easy=True)
        if easy is None:
            return False
        if meta.get("title"):
            easy["title"] = meta["title"]
        if meta.get("artist"):
            easy["artist"] = meta["artist"]
        if meta.get("album"):
            easy["album"] = meta["album"]
        if meta.get("year"):
            easy["date"] = str(meta["year"])
        easy.save()

        if art:
            ext = Path(path).suffix.lower()
            if ext == ".mp3":
                try:
                    tags = ID3(path)
                except ID3NoHeaderError:
                    tags = ID3()
                tags.delall("APIC")
                tags.add(APIC(encoding=3, mime="image/jpeg", type=3, desc="Cover", data=art))
                tags.save(path)
            elif ext in (".m4a", ".mp4"):
                mp4 = MP4(path)
                if mp4.tags is None:
                    mp4.add_tags()
                mp4.tags["covr"] = [MP4Cover(art, imageformat=MP4Cover.FORMAT_JPEG)]
                mp4.save()
        return True
    except Exception:
        return False


# ── Queue metadata ────────────────────────────────────────────────────────────

def _load_queue_meta() -> dict[str, dict]:
    """Return Spotify metadata keyed by track_id from the persisted import queue."""
    queue_path = Path(DATA_PATH) / "queue.json"
    if not queue_path.exists():
        return {}
    try:
        data = json.loads(queue_path.read_text())
        result: dict[str, dict] = {}
        for job in data.values():
            for item in job.get("items", []):
                tid = item.get("track_id")
                if tid:
                    result[tid] = {
                        "title": item.get("title"),
                        "artist": item.get("artist"),
                        "isrc": item.get("isrc"),
                    }
        return result
    except Exception:
        return {}


# ── Main entry point ──────────────────────────────────────────────────────────

async def retag_library() -> None:
    """
    Retag all library files in the background.
    Progress is exposed via get_retag_status().
    """
    global _status
    _status = RetagStatus(status="running")

    try:
        tracks = get_library(LIBRARY_PATH, force_refresh=True)
        queue_meta = _load_queue_meta()
        _status.total = len(tracks)

        # Cache: release_mbid → art bytes (avoid re-fetching same album cover)
        art_cache: dict[str, Optional[bytes]] = {}

        for i, track in enumerate(tracks):
            _status.processed = i + 1
            _status.current_track = track.get("title", "")

            file_path = track["file_path"]
            track_id = track["id"]

            # ── 1. Spotify queue metadata ─────────────────────────────────────
            spotify = queue_meta.get(track_id, {})
            sp_title = spotify.get("title")
            sp_artist = spotify.get("artist")
            isrc = spotify.get("isrc") or track.get("isrc")

            # ── 2. Parse YouTube title as fallback ────────────────────────────
            parsed_title, parsed_artist = _parse_yt_title(track.get("title", ""))

            search_title = sp_title or parsed_title
            search_artist = sp_artist or parsed_artist

            # ── 3. MusicBrainz lookup ─────────────────────────────────────────
            mb = None
            if isrc:
                mb = await _lookup_isrc(isrc)
            if not mb:
                mb = await _lookup_text(search_title, search_artist)

            # ── 4. Build final metadata ───────────────────────────────────────
            if mb:
                final = {
                    # Spotify title/artist wins over MusicBrainz (more precise for these tracks)
                    "title": sp_title or mb["title"] or parsed_title,
                    "artist": sp_artist or mb["artist"] or parsed_artist,
                    "album": mb["album"],
                    "year": mb["year"],
                }
                mbid = mb.get("release_mbid", "")
                if mbid not in art_cache:
                    art_cache[mbid] = await _fetch_art(mbid)
                art = art_cache[mbid]
            else:
                final = {
                    "title": sp_title or parsed_title,
                    "artist": sp_artist or parsed_artist,
                    "album": None,
                    "year": None,
                }
                art = None

            # ── 5. Write to file ──────────────────────────────────────────────
            if _write_tags(file_path, final, art):
                _status.updated += 1
            else:
                _status.failed += 1

        invalidate_cache()
        _status.status = "completed"

    except Exception as exc:
        _status.status = "error"
        _status.current_track = str(exc)
