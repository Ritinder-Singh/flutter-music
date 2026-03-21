"""
Integration tests for the three new library endpoints:
  POST   /library/upload
  DELETE /library/track/{id}
  PATCH  /library/track/{id}
"""

import io
import os
import shutil
import struct
import sys
from pathlib import Path

import pytest

SERVER_ROOT = Path(__file__).parents[3] / "server"
sys.path.insert(0, str(SERVER_ROOT))


# ── Helpers ───────────────────────────────────────────────────────────────────

def _make_minimal_mp3(
    path: Path,
    title: str = "Upload Test",
    artist: str = "Uploader",
    album: str = "Test Album",
) -> None:
    def _id3_frame(fid: bytes, value: str) -> bytes:
        enc_value = value.encode("latin-1")
        size = 1 + len(enc_value)
        return fid + struct.pack(">I", size) + b"\x00\x00" + b"\x00" + enc_value

    id3_header = b"ID3\x03\x00\x00" + b"\x00\x00\x04\x00"
    payload = _id3_frame(b"TIT2", title) + _id3_frame(b"TPE1", artist) + _id3_frame(b"TALB", album)
    padding = b"\x00" * max(0, 512 - len(payload))
    mpeg_header = b"\xff\xfb\x90\xc0"
    mpeg_frame = mpeg_header + b"\x00" * (417 - 4)
    path.write_bytes(id3_header + payload + padding + mpeg_frame * 4)


@pytest.fixture(scope="module")
def upload_dir(tmp_path_factory) -> Path:
    return tmp_path_factory.mktemp("upload_library")


@pytest.fixture(scope="module")
def upload_client(upload_dir):
    os.environ["LIBRARY_PATH"] = str(upload_dir)
    os.environ["DATA_PATH"] = str(upload_dir / "data")
    (upload_dir / "data").mkdir(exist_ok=True)

    from fastapi.testclient import TestClient
    from main import app
    from services.scanner import invalidate_cache

    invalidate_cache()
    with TestClient(app) as client:
        yield client


# ── POST /library/upload ──────────────────────────────────────────────────────

class TestUploadTrack:
    def test_upload_valid_mp3_returns_201(self, upload_client, upload_dir, tmp_path):
        mp3 = tmp_path / "new_song.mp3"
        _make_minimal_mp3(mp3)
        with open(mp3, "rb") as f:
            resp = upload_client.post(
                "/library/upload",
                files={"file": ("new_song.mp3", f, "audio/mpeg")},
            )
        assert resp.status_code == 201
        data = resp.json()
        assert data["title"] == "Upload Test"
        assert data["format"] == "mp3"
        assert "id" in data
        assert "_art" not in data

    def test_upload_duplicate_returns_409(self, upload_client, upload_dir, tmp_path):
        # Upload the same filename a second time
        mp3 = tmp_path / "dupe_song.mp3"
        _make_minimal_mp3(mp3, title="Dupe")
        # First upload should succeed
        with open(mp3, "rb") as f:
            r1 = upload_client.post("/library/upload", files={"file": ("dupe_song.mp3", f, "audio/mpeg")})
        assert r1.status_code == 201
        # Second upload with same filename → 409
        with open(mp3, "rb") as f:
            r2 = upload_client.post("/library/upload", files={"file": ("dupe_song.mp3", f, "audio/mpeg")})
        assert r2.status_code == 409

    def test_upload_unsupported_extension_returns_415(self, upload_client):
        resp = upload_client.post(
            "/library/upload",
            files={"file": ("song.txt", io.BytesIO(b"not audio"), "text/plain")},
        )
        assert resp.status_code == 415

    def test_upload_corrupt_file_returns_422_and_cleans_up(self, upload_client, upload_dir):
        fname = "corrupt_track.mp3"
        dest = upload_dir / fname
        assert not dest.exists()
        resp = upload_client.post(
            "/library/upload",
            files={"file": (fname, io.BytesIO(b"\x00\x00\x00"), "audio/mpeg")},
        )
        assert resp.status_code == 422
        assert not dest.exists(), "Corrupt file should have been deleted"


# ── DELETE /library/track/{id} ────────────────────────────────────────────────

class TestDeleteTrack:
    def _upload_mp3(self, client, tmp_path: Path, name: str) -> dict:
        mp3 = tmp_path / name
        _make_minimal_mp3(mp3, title=name)
        with open(mp3, "rb") as f:
            resp = client.post("/library/upload", files={"file": (name, f, "audio/mpeg")})
        assert resp.status_code == 201
        return resp.json()

    def test_delete_existing_track_returns_204(self, upload_client, tmp_path):
        track = self._upload_mp3(upload_client, tmp_path, "to_delete.mp3")
        resp = upload_client.delete(f"/library/track/{track['id']}")
        assert resp.status_code == 204

    def test_deleted_track_no_longer_in_library(self, upload_client, tmp_path):
        track = self._upload_mp3(upload_client, tmp_path, "gone_track.mp3")
        upload_client.delete(f"/library/track/{track['id']}")
        # Library should be refreshed — track should not appear
        lib = upload_client.get("/library").json()
        ids = [t["id"] for t in lib]
        assert track["id"] not in ids

    def test_delete_nonexistent_track_returns_404(self, upload_client):
        resp = upload_client.delete("/library/track/no-such-id-xyz")
        assert resp.status_code == 404


# ── PATCH /library/track/{id} ─────────────────────────────────────────────────

class TestUpdateTrackMetadata:
    def _upload_mp3(self, client, tmp_path: Path, name: str) -> dict:
        mp3 = tmp_path / name
        _make_minimal_mp3(mp3, title="Original Title", artist="Original Artist")
        with open(mp3, "rb") as f:
            resp = client.post("/library/upload", files={"file": (name, f, "audio/mpeg")})
        assert resp.status_code == 201
        return resp.json()

    def test_patch_title_updates_metadata(self, upload_client, tmp_path):
        track = self._upload_mp3(upload_client, tmp_path, "patchable.mp3")
        resp = upload_client.patch(
            f"/library/track/{track['id']}",
            json={"title": "Updated Title"},
        )
        assert resp.status_code == 200
        assert resp.json()["title"] == "Updated Title"

    def test_patch_multiple_fields(self, upload_client, tmp_path):
        track = self._upload_mp3(upload_client, tmp_path, "multi_patch.mp3")
        resp = upload_client.patch(
            f"/library/track/{track['id']}",
            json={"title": "New Title", "artist": "New Artist", "year": 2024},
        )
        assert resp.status_code == 200
        data = resp.json()
        assert data["title"] == "New Title"
        assert data["artist"] == "New Artist"
        assert data["year"] == 2024

    def test_patch_empty_body_is_no_op(self, upload_client, tmp_path):
        track = self._upload_mp3(upload_client, tmp_path, "noop_patch.mp3")
        resp = upload_client.patch(f"/library/track/{track['id']}", json={})
        assert resp.status_code == 200
        data = resp.json()
        assert data["id"] == track["id"]

    def test_patch_nonexistent_track_returns_404(self, upload_client):
        resp = upload_client.patch("/library/track/ghost-id", json={"title": "Ghost"})
        assert resp.status_code == 404

    def test_patch_isrc_field_accepted(self, upload_client, tmp_path):
        """PATCH /library/track/{id} with isrc should not return an error."""
        track = self._upload_mp3(upload_client, tmp_path, "isrc_patch.mp3")
        resp = upload_client.patch(
            f"/library/track/{track['id']}",
            json={"isrc": "USABC1234567"},
        )
        # isrc write may silently skip for some formats but should not 4xx/5xx
        assert resp.status_code == 200

    def test_trackupdate_model_includes_isrc(self):
        """TrackUpdate Pydantic model should accept isrc field."""
        from models.track import TrackUpdate
        update = TrackUpdate(isrc="USABC1234567")
        assert update.isrc == "USABC1234567"
