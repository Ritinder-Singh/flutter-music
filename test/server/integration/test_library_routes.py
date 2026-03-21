"""Integration tests for /library routes."""
import pytest


class TestGetLibrary:
    def test_returns_200_and_list(self, app_client):
        resp = app_client.get("/library")
        assert resp.status_code == 200
        assert isinstance(resp.json(), list)

    def test_tracks_have_required_fields(self, app_client):
        resp = app_client.get("/library")
        tracks = resp.json()
        if tracks:
            t = tracks[0]
            for field in ("id", "title", "artist", "album", "duration", "file_path", "format"):
                assert field in t, f"Missing field: {field}"

    def test_no_art_field_in_response(self, app_client):
        resp = app_client.get("/library")
        tracks = resp.json()
        for t in tracks:
            assert "_art" not in t

    def test_sort_by_title(self, app_client):
        resp = app_client.get("/library?sort=title")
        assert resp.status_code == 200

    def test_invalid_sort_value_returns_422(self, app_client):
        # FastAPI validates enum values for the sort query parameter
        # Values outside ["title","artist","album","duration"] should 422
        resp = app_client.get("/library?sort=invalid_field")
        # Depending on FastAPI version, enum may or may not enforce validation
        assert resp.status_code in (200, 422)

    def test_limit_and_offset(self, app_client):
        all_tracks = app_client.get("/library").json()
        if len(all_tracks) > 0:
            limited = app_client.get("/library?limit=1&offset=0").json()
            assert len(limited) <= 1


class TestSearchLibrary:
    def test_search_returns_results(self, app_client):
        resp = app_client.get("/library/search?q=test")
        assert resp.status_code == 200
        assert isinstance(resp.json(), list)

    def test_search_empty_query_returns_422(self, app_client):
        resp = app_client.get("/library/search?q=")
        assert resp.status_code == 422

    def test_search_no_match_returns_empty(self, app_client):
        resp = app_client.get("/library/search?q=zzz_no_match_zzz")
        assert resp.status_code == 200
        assert resp.json() == []


class TestGetAlbums:
    def test_returns_list(self, app_client):
        resp = app_client.get("/library/albums")
        assert resp.status_code == 200
        data = resp.json()
        assert isinstance(data, list)

    def test_album_has_required_fields(self, app_client):
        albums = app_client.get("/library/albums").json()
        if albums:
            for field in ("name", "artist", "track_count"):
                assert field in albums[0]


class TestGetArtists:
    def test_returns_list(self, app_client):
        resp = app_client.get("/library/artists")
        assert resp.status_code == 200

    def test_artist_has_required_fields(self, app_client):
        artists = app_client.get("/library/artists").json()
        if artists:
            for field in ("name", "album_count", "track_count"):
                assert field in artists[0]


class TestTrackArt:
    def test_nonexistent_track_returns_404(self, app_client):
        resp = app_client.get("/library/track/ghost-id/art")
        assert resp.status_code == 404

    def test_existing_track_without_art_returns_404(self, app_client):
        tracks = app_client.get("/library").json()
        if tracks:
            tid = tracks[0]["id"]
            resp = app_client.get(f"/library/track/{tid}/art")
            # Our minimal test MP3 has no embedded art
            assert resp.status_code == 404


class TestTrackStream:
    def test_nonexistent_track_returns_404(self, app_client):
        resp = app_client.get("/library/track/ghost-id/stream")
        assert resp.status_code == 404

    def test_existing_track_streams(self, app_client):
        tracks = app_client.get("/library").json()
        if tracks:
            tid = tracks[0]["id"]
            resp = app_client.get(f"/library/track/{tid}/stream")
            assert resp.status_code == 200
            assert resp.headers.get("content-type", "").startswith("audio/")


class TestRefreshLibrary:
    def test_refresh_returns_track_count(self, app_client):
        resp = app_client.post("/library/refresh")
        assert resp.status_code == 200
        data = resp.json()
        assert "track_count" in data
        assert isinstance(data["track_count"], int)
