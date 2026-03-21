"""
Sync service — Rockbox-native sync via direct file copy.

Rockbox reads audio files directly from the FAT32 filesystem, so no iTunes
database manipulation is needed. Files are copied to /Music/PixelPod/ on the
iPod with sanitised filenames. Playlists are written as M3U files that Rockbox
can read natively.

Runs in a daemon thread so it never blocks FastAPI's event loop.
Progress is tracked in a global SyncStatus singleton polled by /sync/status.
"""

import os
import re
import shutil
import threading
from dataclasses import dataclass, field
from pathlib import Path
from typing import Optional

from services.ipod import find_ipod
from services.scanner import get_library
from services.storage import load_playlists

LIBRARY_PATH = os.getenv("LIBRARY_PATH", os.path.expanduser("~/Music"))

# Folder on the iPod where PixelPod stores its music
IPOD_MUSIC_DIR = "Music/PixelPod"
# Folder where PixelPod writes M3U playlists for Rockbox
IPOD_PLAYLIST_DIR = "Playlists/PixelPod"


# ── Status model ──────────────────────────────────────────────────────────────

@dataclass
class SyncStatus:
    status: str = "idle"          # idle | running | completed | cancelled | error
    simulation_mode: bool = False

    ipod_connected: bool = False
    ipod_mount: Optional[str] = None
    ipod_free_bytes: int = 0
    ipod_total_bytes: int = 0

    total: int = 0
    processed: int = 0
    current_track: str = ""

    added: int = 0
    skipped: int = 0
    removed: int = 0
    errors: list = field(default_factory=list)

    def reset(self) -> None:
        self.status = "idle"
        self.simulation_mode = False
        self.total = 0
        self.processed = 0
        self.current_track = ""
        self.added = 0
        self.skipped = 0
        self.removed = 0
        self.errors = []

    @property
    def progress_pct(self) -> float:
        if self.total == 0:
            return 0.0
        return round(self.processed / self.total * 100, 1)


# ── Singleton state ───────────────────────────────────────────────────────────

_status = SyncStatus()
_status_lock = threading.Lock()
_cancel_event = threading.Event()


def get_status() -> SyncStatus:
    with _status_lock:
        mount = find_ipod()
        _status.ipod_connected = mount is not None
        _status.ipod_mount = mount
        if mount:
            try:
                usage = shutil.disk_usage(mount)
                _status.ipod_free_bytes = usage.free
                _status.ipod_total_bytes = usage.total
            except Exception:
                _status.ipod_free_bytes = 0
                _status.ipod_total_bytes = 0
        else:
            _status.ipod_free_bytes = 0
            _status.ipod_total_bytes = 0
        return _status


def cancel_sync() -> bool:
    with _status_lock:
        if _status.status != "running":
            return False
    _cancel_event.set()
    return True


# ── Helpers ───────────────────────────────────────────────────────────────────

def _safe_filename(name: str, max_len: int = 100) -> str:
    """Strip characters that are illegal on FAT32 and trim to max_len."""
    name = re.sub(r'[\\/:*?"<>|]', "_", name)
    # Also strip full-width characters that can cause issues
    name = name.strip(". ")
    return name[:max_len] if name else "track"


def _ipod_filename(track: dict) -> str:
    """
    Build a human-readable filename for the track on the iPod.
    Format: Artist - Title.ext
    """
    ext = Path(track["file_path"]).suffix or ".m4a"
    artist = _safe_filename(track.get("artist") or "Unknown Artist")
    title = _safe_filename(track.get("title") or "Unknown Title")
    return f"{artist} - {title}{ext}"


# ── Sync logic ────────────────────────────────────────────────────────────────

def start_sync(
    playlist_ids: Optional[list[str]] = None,
    dry_run: bool = False,
) -> bool:
    with _status_lock:
        if _status.status == "running":
            return False
        _status.reset()
        _status.status = "running"
        _cancel_event.clear()

    thread = threading.Thread(
        target=_run_sync,
        args=(playlist_ids, dry_run),
        daemon=True,
        name="pixelpod-sync",
    )
    thread.start()
    return True


def _run_sync(playlist_ids: Optional[list[str]], dry_run: bool) -> None:
    try:
        _do_sync(playlist_ids, dry_run)
    except Exception as e:
        with _status_lock:
            _status.status = "error"
            _status.errors.append(f"Unexpected error: {e}")


def _do_sync(playlist_ids: Optional[list[str]], dry_run: bool) -> None:
    # ── 1. Find iPod ─────────────────────────────────────────────────────────
    mount = find_ipod()
    if not mount:
        with _status_lock:
            _status.status = "error"
            _status.errors.append("No iPod found. Connect your iPod and try again.")
        return

    music_root = Path(mount) / IPOD_MUSIC_DIR
    playlist_root = Path(mount) / IPOD_PLAYLIST_DIR

    with _status_lock:
        _status.simulation_mode = dry_run

    # ── 2. Determine tracks to sync ──────────────────────────────────────────
    library = get_library(LIBRARY_PATH)

    if playlist_ids:
        playlists = load_playlists()
        track_ids: set[str] = set()
        for pid in playlist_ids:
            pl = playlists.get(pid)
            if pl:
                track_ids.update(pl.get("track_ids", []))
        tracks_to_sync = [t for t in library if t["id"] in track_ids]
    else:
        tracks_to_sync = list(library)

    with _status_lock:
        _status.total = len(tracks_to_sync)

    if not tracks_to_sync:
        with _status_lock:
            _status.status = "completed"
        return

    # ── 3. Build set of files already on iPod ────────────────────────────────
    existing_files: set[str] = set()
    if not dry_run and music_root.exists():
        existing_files = {f.name for f in music_root.iterdir() if f.is_file()}

    if not dry_run:
        music_root.mkdir(parents=True, exist_ok=True)

    # ── 4. Copy missing tracks ────────────────────────────────────────────────
    synced_filenames: dict[str, str] = {}  # track_id → iPod filename

    for i, track in enumerate(tracks_to_sync):
        if _cancel_event.is_set():
            with _status_lock:
                _status.status = "cancelled"
                _status.current_track = ""
            return

        with _status_lock:
            _status.processed = i + 1
            _status.current_track = track.get("title", "")

        dest_name = _ipod_filename(track)
        synced_filenames[track["id"]] = dest_name

        if dest_name in existing_files:
            with _status_lock:
                _status.skipped += 1
            continue

        if dry_run:
            with _status_lock:
                _status.added += 1
            continue

        dest_path = music_root / dest_name
        try:
            shutil.copy2(track["file_path"], dest_path)
            existing_files.add(dest_name)
            with _status_lock:
                _status.added += 1
        except Exception as exc:
            with _status_lock:
                _status.errors.append(f"Failed to copy {track.get('title', '')}: {exc}")

    # ── 5. Write M3U playlists for Rockbox ───────────────────────────────────
    if not dry_run and playlist_ids:
        playlists = load_playlists()
        track_map = {t["id"]: t for t in library}
        playlist_root.mkdir(parents=True, exist_ok=True)

        for pid in playlist_ids:
            pl = playlists.get(pid)
            if not pl:
                continue
            pl_name = _safe_filename(pl.get("name", "Playlist"))
            m3u_path = playlist_root / f"{pl_name}.m3u"
            lines = ["#EXTM3U"]
            for tid in pl.get("track_ids", []):
                track = track_map.get(tid)
                fname = synced_filenames.get(tid)
                if track and fname:
                    artist = track.get("artist", "")
                    title = track.get("title", "")
                    lines.append(f"#EXTINF:-1,{artist} - {title}")
                    # Rockbox M3U path relative to playlist file location
                    lines.append(f"../../{IPOD_MUSIC_DIR}/{fname}")
            try:
                m3u_path.write_text("\n".join(lines) + "\n")
            except Exception:
                pass

    # ── 6. Remove tracks no longer in library (full sync only) ───────────────
    if not dry_run and not playlist_ids and music_root.exists():
        wanted = {_ipod_filename(t) for t in tracks_to_sync}
        for f in list(music_root.iterdir()):
            if f.is_file() and f.name not in wanted:
                try:
                    f.unlink()
                    with _status_lock:
                        _status.removed += 1
                except Exception:
                    pass

    with _status_lock:
        _status.status = "completed"
        _status.current_track = ""
