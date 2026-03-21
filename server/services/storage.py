"""
Lightweight JSON-file persistence for playlists.
All reads/writes go through this module so swapping to SQLite later is isolated.
"""

import json
import os
from pathlib import Path
from typing import Optional

from models.playlist import Playlist

DATA_DIR = Path(os.getenv("DATA_PATH", "./data"))
PLAYLISTS_FILE = DATA_DIR / "playlists.json"


def _ensure_data_dir() -> None:
    DATA_DIR.mkdir(parents=True, exist_ok=True)


def load_playlists() -> dict[str, dict]:
    _ensure_data_dir()
    if not PLAYLISTS_FILE.exists():
        return {}
    with open(PLAYLISTS_FILE, "r") as f:
        return json.load(f)


def save_playlists(playlists: dict[str, dict]) -> None:
    _ensure_data_dir()
    with open(PLAYLISTS_FILE, "w") as f:
        json.dump(playlists, f, indent=2, default=str)


def get_playlist(playlist_id: str) -> Optional[dict]:
    return load_playlists().get(playlist_id)


def put_playlist(playlist: Playlist) -> None:
    playlists = load_playlists()
    playlists[playlist.id] = playlist.model_dump()
    save_playlists(playlists)


def delete_playlist(playlist_id: str) -> bool:
    playlists = load_playlists()
    if playlist_id not in playlists:
        return False
    del playlists[playlist_id]
    save_playlists(playlists)
    return True
