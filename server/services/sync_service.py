"""
Sync service — diffs the library against the iPod and copies/removes tracks.

Runs in a daemon thread so it never blocks FastAPI's event loop.
Progress is tracked in a global SyncStatus singleton and polled by the /sync/status endpoint.
"""

import os
import threading
from dataclasses import dataclass, field
from typing import Optional

from services.ipod import find_ipod, iPodDevice
from services.scanner import get_library
from services.storage import load_playlists

LIBRARY_PATH = os.getenv("LIBRARY_PATH", os.path.expanduser("~/Music"))


# ── Status model ──────────────────────────────────────────────────────────────

@dataclass
class SyncStatus:
    # Overall state
    status: str = "idle"          # idle | running | completed | cancelled | error
    simulation_mode: bool = False  # True when libgpod is unavailable

    # iPod info (refreshed on every /sync/status call)
    ipod_connected: bool = False
    ipod_mount: Optional[str] = None
    ipod_free_bytes: int = 0
    ipod_total_bytes: int = 0

    # Progress
    total: int = 0
    processed: int = 0
    current_track: str = ""

    # Results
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
    """
    Returns the current sync status, also refreshing iPod connection info.
    Safe to call from any thread.
    """
    with _status_lock:
        mount = find_ipod()
        _status.ipod_connected = mount is not None
        _status.ipod_mount = mount
        if mount:
            try:
                import shutil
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
    """Signal the running sync to stop. Returns False if no sync is running."""
    with _status_lock:
        if _status.status != "running":
            return False
    _cancel_event.set()
    return True


# ── Sync logic ────────────────────────────────────────────────────────────────

def start_sync(
    playlist_ids: Optional[list[str]] = None,
    dry_run: bool = False,
) -> bool:
    """
    Start a sync in a background daemon thread.
    Returns False if a sync is already running.
    """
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
        if not dry_run:
            with _status_lock:
                _status.status = "error"
                _status.errors.append("No iPod found. Connect your iPod and try again.")
            return
        # Dry run with no iPod — simulate against an empty device
        mount = "/dev/null/simulated-ipod"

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
        _status.simulation_mode = dry_run

    if not tracks_to_sync:
        with _status_lock:
            _status.status = "completed"
        return

    # ── 3. Open iPod and run diff ────────────────────────────────────────────
    with iPodDevice(mount) as ipod:
        with _status_lock:
            _status.simulation_mode = ipod.simulation_mode or dry_run

        # Build a set of (title, artist) tuples already on the iPod
        existing_keys: set[tuple] = {
            (t["title"].lower(), t["artist"].lower())
            for t in ipod.get_tracks()
        }

        # ── 4. Add missing tracks ─────────────────────────────────────────────
        for i, track in enumerate(tracks_to_sync):
            if _cancel_event.is_set():
                with _status_lock:
                    _status.status = "cancelled"
                    _status.current_track = ""
                return

            with _status_lock:
                _status.processed = i + 1
                _status.current_track = track["title"]

            key = (track["title"].lower(), track["artist"].lower())

            if key in existing_keys:
                with _status_lock:
                    _status.skipped += 1
                continue

            if not dry_run:
                success = ipod.add_track(track["file_path"], track)
            else:
                success = True  # dry run always succeeds

            with _status_lock:
                if success:
                    _status.added += 1
                    existing_keys.add(key)
                else:
                    _status.errors.append(f"Failed to add: {track['title']}")

        # ── 5. Sync playlists to iPod ─────────────────────────────────────────
        if playlist_ids and not dry_run:
            playlists = load_playlists()
            track_map = {t["id"]: t["title"] for t in library}
            for pid in playlist_ids:
                pl = playlists.get(pid)
                if pl:
                    titles = [track_map[tid] for tid in pl.get("track_ids", []) if tid in track_map]
                    ipod.sync_playlist(pl["name"], titles)

    with _status_lock:
        _status.status = "completed"
        _status.current_track = ""
