"""
iPod device detection and database abstraction.

When libgpod Python bindings are available (requires `apt-get install libgpod-dev python3-gpod`
on Raspberry Pi), full read/write sync is performed. Without them, the service runs in
simulation mode — the full sync flow executes but no files are written to the iPod.
This lets the UI and sync logic be tested without hardware.
"""

import os
import sys
import shutil
from pathlib import Path
from typing import Optional

# libgpod Python bindings — try the system package first (rare), then fall back
# to our ctypes shim (gpod_ctypes.py + gpod_shim.so) compiled against libgpod-dev.
try:
    import gpod  # type: ignore[import]
    GPOD_AVAILABLE = True
except ImportError:
    try:
        import sys as _sys, os as _os
        _sys.path.insert(0, _os.path.dirname(__file__))
        import gpod_ctypes as gpod  # type: ignore[import]
        GPOD_AVAILABLE = True
    except Exception:
        GPOD_AVAILABLE = False

# Folder name inside the iPod's filesystem that identifies it
_IPOD_MARKER = "iPod_Control"

# On iPod Classic, audio files live in iPod_Control/Music/F{xx}/ subdirectories
# Each folder holds up to 256 files; we round-robin through 50 folders
_MUSIC_FOLDER_COUNT = 50


def find_ipod() -> Optional[str]:
    """
    Scan mounted volumes and return the mount path of the first iPod found,
    or None if no iPod is connected.
    """
    if sys.platform == "darwin":
        search_roots = ["/Volumes"]
    else:
        # Linux (Raspberry Pi) — check common automount locations
        search_roots = ["/media", "/mnt", "/run/media"]

    for root in search_roots:
        if not os.path.exists(root):
            continue
        try:
            for entry in os.scandir(root):
                if entry.is_dir() and os.path.isdir(os.path.join(entry.path, _IPOD_MARKER)):
                    return entry.path
                # Some automounters nest under username: /media/<user>/<volume>
                if entry.is_dir():
                    for sub in os.scandir(entry.path):
                        if sub.is_dir() and os.path.isdir(os.path.join(sub.path, _IPOD_MARKER)):
                            return sub.path
        except (PermissionError, NotADirectoryError):
            continue
    return None


class iPodDevice:
    """
    Wraps an iPod mount point and provides track read/write operations.

    Usage:
        with iPodDevice(mount_point) as ipod:
            tracks = ipod.get_tracks()
            ipod.add_track(source_path, track_info)
        # database is committed on __exit__
    """

    def __init__(self, mount_point: str):
        self.mount_point = mount_point
        self.control_path = os.path.join(mount_point, _IPOD_MARKER)
        self.music_path = os.path.join(self.control_path, "Music")
        self.simulation_mode = not GPOD_AVAILABLE
        self._db = None

    # ── Context manager ───────────────────────────────────────────────────────

    def __enter__(self) -> "iPodDevice":
        if GPOD_AVAILABLE:
            self._db = gpod.Database(self.mount_point)
        return self

    def __exit__(self, exc_type, exc_val, exc_tb) -> None:
        if self._db is not None:
            try:
                if exc_type is None:
                    self._db.copy_delayed_files()
                self._db.close()
            except Exception:
                pass
            self._db = None

    # ── Info ──────────────────────────────────────────────────────────────────

    @property
    def free_bytes(self) -> int:
        try:
            return shutil.disk_usage(self.mount_point).free
        except Exception:
            return 0

    @property
    def total_bytes(self) -> int:
        try:
            return shutil.disk_usage(self.mount_point).total
        except Exception:
            return 0

    # ── Read ──────────────────────────────────────────────────────────────────

    def get_tracks(self) -> list[dict]:
        """Return all tracks currently on the iPod as dicts with title/artist keys."""
        if not GPOD_AVAILABLE or self._db is None:
            return []
        tracks = []
        for t in self._db:
            tracks.append({
                "title": t.get("title") or "",
                "artist": t.get("artist") or "",
                "album": t.get("album") or "",
                "ipod_path": t.get("ipod_path") or "",
            })
        return tracks

    def get_playlists(self) -> list[dict]:
        """Return playlists currently on the iPod."""
        if not GPOD_AVAILABLE or self._db is None:
            return []
        result = []
        for pl in self._db.Playlists:
            result.append({
                "name": pl.name,
                "track_count": len(pl),
            })
        return result

    # ── Write ─────────────────────────────────────────────────────────────────

    def add_track(self, source_path: str, track_info: dict) -> bool:
        """
        Add a track to the iPod. In simulation mode, logs the action and returns True.
        Returns True on success, False on failure.
        """
        if self.simulation_mode:
            return True  # simulated success

        if self._db is None:
            return False

        try:
            track = gpod.Track(source_path)
            # Override tags from our library metadata to ensure consistency
            track["title"] = track_info.get("title", "")
            track["artist"] = track_info.get("artist", "")
            track["album"] = track_info.get("album", "")
            if track_info.get("track_number"):
                track["track_nr"] = track_info["track_number"]
            self._db.add(track)
            return True
        except Exception:
            return False

    def remove_track_by_path(self, ipod_path: str) -> bool:
        """Remove a track from the iPod by its on-device path."""
        if self.simulation_mode or self._db is None:
            return True
        try:
            for t in list(self._db):
                if t.get("ipod_path") == ipod_path:
                    self._db.remove(t)
                    return True
            return False
        except Exception:
            return False

    def sync_playlist(self, name: str, track_titles: list[str]) -> bool:
        """Create or update a named playlist on the iPod."""
        if self.simulation_mode or self._db is None:
            return True
        try:
            # Remove existing playlist with same name
            for pl in list(self._db.Playlists):
                if pl.name == name and not pl.master:
                    self._db.remove(pl)

            pl = gpod.Playlist(name)
            for t in self._db:
                if t.get("title") in track_titles:
                    pl.add(t)
            self._db.add(pl)
            return True
        except Exception:
            return False
