import hashlib
import base64
import os
from pathlib import Path
from typing import Optional

import mutagen
from mutagen.mp3 import MP3
from mutagen.flac import FLAC
from mutagen.mp4 import MP4

SUPPORTED_EXTENSIONS = {".mp3", ".flac", ".m4a", ".ogg", ".wav", ".aac"}


def _file_id(file_path: str) -> str:
    """Stable ID derived from the file path."""
    return hashlib.md5(file_path.encode()).hexdigest()


def _get_album_art(raw) -> Optional[str]:
    """Extract embedded album art and return as base64 string."""
    try:
        if isinstance(raw, MP3) and raw.tags:
            for tag in raw.tags.values():
                if tag.__class__.__name__ == "APIC":
                    return base64.b64encode(tag.data).decode()
        elif isinstance(raw, FLAC) and raw.pictures:
            return base64.b64encode(raw.pictures[0].data).decode()
        elif isinstance(raw, MP4) and raw.tags and "covr" in raw.tags:
            return base64.b64encode(bytes(raw.tags["covr"][0])).decode()
    except Exception:
        pass
    return None


def scan_track(file_path: str) -> Optional[dict]:
    """Parse a single audio file and return a Track dict, or None if unsupported."""
    path = Path(file_path)
    if path.suffix.lower() not in SUPPORTED_EXTENSIONS:
        return None

    try:
        # easy=True normalises tag keys across all formats (title, artist, album, etc.)
        easy = mutagen.File(file_path, easy=True)
        raw = mutagen.File(file_path, easy=False)
        if easy is None:
            return None

        tags = easy.tags or {}
        duration = round(getattr(easy.info, "length", 0.0), 2)

        def get(key: str, default: str) -> str:
            val = tags.get(key)
            return str(val[0]) if val else default

        track_number: Optional[int] = None
        tn = tags.get("tracknumber")
        if tn:
            try:
                track_number = int(str(tn[0]).split("/")[0])
            except (ValueError, IndexError):
                pass

        year: Optional[int] = None
        date = tags.get("date")
        if date:
            try:
                year = int(str(date[0])[:4])
            except (ValueError, IndexError):
                pass

        isrc: Optional[str] = None
        isrc_val = tags.get("isrc")
        if isrc_val:
            isrc = str(isrc_val[0])

        return {
            "id": _file_id(file_path),
            "title": get("title", path.stem),
            "artist": get("artist", "Unknown Artist"),
            "album": get("album", "Unknown Album"),
            "duration": duration,
            "file_path": file_path,
            "format": path.suffix.lower().lstrip("."),
            "track_number": track_number,
            "year": year,
            "isrc": isrc,
            # art is kept separate — not included in list responses
            "_art": _get_album_art(raw),
        }
    except Exception:
        return None


def scan_library(library_path: str) -> list[dict]:
    """Recursively scan a directory and return all recognised audio tracks."""
    tracks = []
    for root, _, files in os.walk(library_path):
        for file in sorted(files):
            full_path = os.path.join(root, file)
            track = scan_track(full_path)
            if track:
                tracks.append(track)
    return tracks


# ── Module-level cache (shared by library routes and sync service) ────────────

_library_cache: list[dict] = []


def get_library(library_path: str, force_refresh: bool = False) -> list[dict]:
    """Return the cached library, scanning if empty or forced."""
    global _library_cache
    if not _library_cache or force_refresh:
        _library_cache = scan_library(library_path)
    return _library_cache


def invalidate_cache() -> None:
    global _library_cache
    _library_cache = []
