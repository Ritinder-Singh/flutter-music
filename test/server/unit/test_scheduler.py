"""
Unit tests for services/scheduler.py — linked playlist persistence and CRUD.
"""
import json
from pathlib import Path
from unittest.mock import MagicMock, patch

import pytest


# ── load_linked_playlists ─────────────────────────────────────────────────────

def test_load_linked_playlists_missing_file(tmp_path):
    with patch("services.scheduler.LINKED_PLAYLISTS_PATH", tmp_path / "no_file.json"), \
         patch("services.scheduler.DATA_PATH", str(tmp_path)):
        from services.scheduler import load_linked_playlists
        result = load_linked_playlists()
    assert result == []


def test_load_linked_playlists_empty_list(tmp_path):
    pl_path = tmp_path / "linked_playlists.json"
    pl_path.write_text("[]")
    with patch("services.scheduler.LINKED_PLAYLISTS_PATH", pl_path), \
         patch("services.scheduler.DATA_PATH", str(tmp_path)):
        from services.scheduler import load_linked_playlists
        result = load_linked_playlists()
    assert result == []


def test_load_linked_playlists_corrupt_file_returns_empty(tmp_path):
    pl_path = tmp_path / "linked_playlists.json"
    pl_path.write_text("not valid json {{{{")
    with patch("services.scheduler.LINKED_PLAYLISTS_PATH", pl_path), \
         patch("services.scheduler.DATA_PATH", str(tmp_path)):
        from services.scheduler import load_linked_playlists
        result = load_linked_playlists()
    assert result == []


def test_load_linked_playlists_returns_models(tmp_path):
    from datetime import datetime, timezone
    pl_path = tmp_path / "linked_playlists.json"
    now = datetime.now(timezone.utc).isoformat()
    data = [{
        "id": "pl-1",
        "source_url": "https://open.spotify.com/playlist/abc",
        "service": "spotify",
        "pixelpod_playlist_id": "pp-1",
        "playlist_name": "My Mix",
        "schedule": "nightly",
        "created_at": now,
        "last_synced_at": None,
    }]
    pl_path.write_text(json.dumps(data))
    with patch("services.scheduler.LINKED_PLAYLISTS_PATH", pl_path), \
         patch("services.scheduler.DATA_PATH", str(tmp_path)):
        from services.scheduler import load_linked_playlists
        result = load_linked_playlists()
    assert len(result) == 1
    assert result[0].playlist_name == "My Mix"
    assert result[0].service == "spotify"


# ── add_linked_playlist ───────────────────────────────────────────────────────

def test_add_linked_playlist_persists(tmp_path):
    pl_path = tmp_path / "linked_playlists.json"
    mock_scheduler = MagicMock()
    mock_scheduler.running = False

    with patch("services.scheduler.LINKED_PLAYLISTS_PATH", pl_path), \
         patch("services.scheduler.DATA_PATH", str(tmp_path)), \
         patch("services.scheduler._scheduler", mock_scheduler):
        from services.scheduler import add_linked_playlist
        pl = add_linked_playlist(
            source_url="https://open.spotify.com/playlist/xyz",
            service="spotify",
            pixelpod_playlist_id="pp-99",
            playlist_name="Chill Vibes",
            schedule="nightly",
        )

    assert pl.id is not None
    assert pl.playlist_name == "Chill Vibes"
    # File was written
    saved = json.loads(pl_path.read_text())
    assert len(saved) == 1
    assert saved[0]["playlist_name"] == "Chill Vibes"


# ── remove_linked_playlist ────────────────────────────────────────────────────

def test_remove_linked_playlist_existing(tmp_path):
    from datetime import datetime, timezone
    pl_path = tmp_path / "linked_playlists.json"
    now = datetime.now(timezone.utc).isoformat()
    data = [{
        "id": "pl-1",
        "source_url": "https://open.spotify.com/playlist/abc",
        "service": "spotify",
        "pixelpod_playlist_id": "pp-1",
        "playlist_name": "My Mix",
        "schedule": "nightly",
        "created_at": now,
        "last_synced_at": None,
    }]
    pl_path.write_text(json.dumps(data))

    mock_scheduler = MagicMock()
    mock_scheduler.get_job.return_value = None

    with patch("services.scheduler.LINKED_PLAYLISTS_PATH", pl_path), \
         patch("services.scheduler.DATA_PATH", str(tmp_path)), \
         patch("services.scheduler._scheduler", mock_scheduler):
        from services.scheduler import remove_linked_playlist
        result = remove_linked_playlist("pl-1")

    assert result is True
    saved = json.loads(pl_path.read_text())
    assert saved == []


def test_remove_linked_playlist_nonexistent(tmp_path):
    pl_path = tmp_path / "linked_playlists.json"
    pl_path.write_text("[]")

    mock_scheduler = MagicMock()
    with patch("services.scheduler.LINKED_PLAYLISTS_PATH", pl_path), \
         patch("services.scheduler.DATA_PATH", str(tmp_path)), \
         patch("services.scheduler._scheduler", mock_scheduler):
        from services.scheduler import remove_linked_playlist
        result = remove_linked_playlist("no-such-id")

    assert result is False
