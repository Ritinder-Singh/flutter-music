"""Unit tests for playlist JSON storage service."""
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[3] / "prod" / "bin" / "server"))


@pytest.fixture()
def storage(tmp_path, monkeypatch):
    """Fresh storage module pointing at a temp directory."""
    import importlib
    monkeypatch.setenv("DATA_PATH", str(tmp_path))
    import services.storage as mod
    importlib.reload(mod)
    return mod


class TestStorage:
    def test_load_playlists_returns_empty_dict_when_no_file(self, storage):
        result = storage.load_playlists()
        assert result == {}

    def test_save_and_load_roundtrip(self, storage):
        data = {"id1": {"id": "id1", "name": "Chill", "tracks": []}}
        storage.save_playlists(data)
        loaded = storage.load_playlists()
        assert loaded == data

    def test_put_playlist_creates_new(self, storage):
        from models.playlist import Playlist
        from datetime import datetime, timezone
        pl = Playlist(
            id="new-id",
            name="New",
            track_ids=[],
            created_at=datetime.now(timezone.utc),
            updated_at=datetime.now(timezone.utc),
        )
        storage.put_playlist(pl)
        result = storage.get_playlist("new-id")
        assert result is not None
        assert result["name"] == "New"

    def test_put_playlist_updates_existing(self, storage):
        from models.playlist import Playlist
        from datetime import datetime, timezone
        now = datetime.now(timezone.utc)
        pl = Playlist(id="upd", name="Before", track_ids=[], created_at=now, updated_at=now)
        storage.put_playlist(pl)
        updated = Playlist(id="upd", name="After", track_ids=["t1"], created_at=now, updated_at=now)
        storage.put_playlist(updated)
        result = storage.get_playlist("upd")
        assert result["name"] == "After"
        assert "t1" in result["track_ids"]

    def test_delete_playlist(self, storage):
        from models.playlist import Playlist
        from datetime import datetime, timezone
        now = datetime.now(timezone.utc)
        pl = Playlist(id="del", name="ToDelete", track_ids=[], created_at=now, updated_at=now)
        storage.put_playlist(pl)
        deleted = storage.delete_playlist("del")
        assert deleted is True
        assert storage.get_playlist("del") is None

    def test_delete_nonexistent_returns_false(self, storage):
        assert storage.delete_playlist("ghost") is False

    def test_get_nonexistent_returns_none(self, storage):
        assert storage.get_playlist("nope") is None

    def test_multiple_playlists(self, storage):
        from models.playlist import Playlist
        from datetime import datetime, timezone
        now = datetime.now(timezone.utc)
        for i in range(5):
            pl = Playlist(
                id=str(i), name=f"PL{i}", track_ids=[], created_at=now, updated_at=now
            )
            storage.put_playlist(pl)
        all_pl = storage.load_playlists()
        assert len(all_pl) == 5
