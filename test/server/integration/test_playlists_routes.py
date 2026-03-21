"""Integration tests for /playlists routes (full CRUD)."""
import pytest


@pytest.fixture(autouse=True)
def clean_playlists(app_client):
    """Delete all playlists before and after each test for isolation."""
    def purge():
        for pl in app_client.get("/playlists").json():
            app_client.delete(f"/playlists/{pl['id']}")
    purge()
    yield
    purge()


class TestCreatePlaylist:
    def test_create_returns_201_with_id(self, app_client):
        resp = app_client.post("/playlists", json={"name": "My Playlist"})
        assert resp.status_code == 201
        data = resp.json()
        assert "id" in data
        assert data["name"] == "My Playlist"
        assert "created_at" in data
        assert data["track_ids"] == []

    def test_create_with_track_ids(self, app_client):
        resp = app_client.post(
            "/playlists",
            json={"name": "With Tracks", "track_ids": ["t1", "t2"]},
        )
        assert resp.status_code == 201
        assert resp.json()["track_ids"] == ["t1", "t2"]

    def test_create_missing_name_returns_422(self, app_client):
        resp = app_client.post("/playlists", json={})
        assert resp.status_code == 422


class TestListPlaylists:
    def test_empty_when_none_created(self, app_client):
        resp = app_client.get("/playlists")
        assert resp.status_code == 200
        assert resp.json() == []

    def test_lists_created_playlists(self, app_client):
        app_client.post("/playlists", json={"name": "A"})
        app_client.post("/playlists", json={"name": "B"})
        resp = app_client.get("/playlists")
        assert len(resp.json()) == 2


class TestGetPlaylist:
    def test_get_existing_playlist(self, app_client):
        created = app_client.post("/playlists", json={"name": "GetMe"}).json()
        resp = app_client.get(f"/playlists/{created['id']}")
        assert resp.status_code == 200
        assert resp.json()["name"] == "GetMe"

    def test_get_nonexistent_returns_404(self, app_client):
        resp = app_client.get("/playlists/ghost-id")
        assert resp.status_code == 404


class TestUpdatePlaylist:
    def test_update_name_via_put(self, app_client):
        pl = app_client.post("/playlists", json={"name": "Old Name"}).json()
        resp = app_client.put(
            f"/playlists/{pl['id']}",
            json={"name": "New Name", "track_ids": []},
        )
        assert resp.status_code == 200
        assert resp.json()["name"] == "New Name"

    def test_update_track_ids_via_put(self, app_client):
        pl = app_client.post("/playlists", json={"name": "Tracks"}).json()
        resp = app_client.put(
            f"/playlists/{pl['id']}",
            json={"track_ids": ["t1", "t2", "t3"]},
        )
        assert resp.status_code == 200
        assert resp.json()["track_ids"] == ["t1", "t2", "t3"]

    def test_update_nonexistent_returns_404(self, app_client):
        resp = app_client.put(
            "/playlists/ghost-id",
            json={"name": "X"},
        )
        assert resp.status_code == 404


class TestDeletePlaylist:
    def test_delete_existing_playlist(self, app_client):
        pl = app_client.post("/playlists", json={"name": "DeleteMe"}).json()
        resp = app_client.delete(f"/playlists/{pl['id']}")
        assert resp.status_code == 204
        assert app_client.get(f"/playlists/{pl['id']}").status_code == 404

    def test_delete_nonexistent_returns_404(self, app_client):
        resp = app_client.delete("/playlists/ghost-id")
        assert resp.status_code == 404
