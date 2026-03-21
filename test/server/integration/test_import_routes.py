"""
Integration tests for routes/import_routes.py — import queue and linked playlists.

create_import_job spawns a background asyncio.Task (_run_job). We patch it to
prevent actual yt-dlp/spotdl subprocess calls in the test environment.
"""
import asyncio
from datetime import datetime, timezone
from unittest.mock import AsyncMock, patch

import pytest

from models.import_job import DownloadItemStatus, ImportJob, QueueStatus


@pytest.fixture(autouse=True)
def _reset_importer():
    """Clear in-memory job state before and after each test."""
    import services.importer as imp
    imp._jobs.clear()
    imp._semaphore = None
    yield
    imp._jobs.clear()
    imp._semaphore = None


# ── GET /import/queue ─────────────────────────────────────────────────────────

def test_get_queue_empty(app_client):
    resp = app_client.get("/import/queue")
    assert resp.status_code == 200
    assert resp.json() == {"jobs": []}


def test_get_queue_contains_created_job(app_client):
    from models.import_job import ImportJob, QueueStatus
    import services.importer as imp

    now = datetime.now(timezone.utc)
    job = ImportJob(
        id="job-test-1",
        source_url="https://open.spotify.com/playlist/abc",
        service="spotify",
        playlist_name="Test Playlist",
        status=QueueStatus.PENDING,
        created_at=now,
        updated_at=now,
    )
    imp._jobs["job-test-1"] = job

    resp = app_client.get("/import/queue")
    assert resp.status_code == 200
    jobs = resp.json()["jobs"]
    assert len(jobs) == 1
    assert jobs[0]["id"] == "job-test-1"


# ── POST /import/playlist ─────────────────────────────────────────────────────

def test_import_playlist_invalid_url_returns_422(app_client):
    resp = app_client.post("/import/playlist", json={"url": "https://soundcloud.com/artist/track"})
    assert resp.status_code == 422


def test_import_playlist_spotify_url_accepted(app_client):
    async def _noop_run(job_id):
        pass

    with patch("asyncio.create_task"):
        resp = app_client.post(
            "/import/playlist",
            json={"url": "https://open.spotify.com/playlist/test123"},
        )
    assert resp.status_code == 202
    data = resp.json()
    assert data["service"] == "spotify"
    assert "id" in data


def test_import_playlist_youtube_url_accepted(app_client):
    with patch("asyncio.create_task"):
        resp = app_client.post(
            "/import/playlist",
            json={"url": "https://music.youtube.com/playlist?list=PLtest"},
        )
    assert resp.status_code == 202
    assert resp.json()["service"] == "youtube_music"


def test_import_playlist_apple_music_url_accepted(app_client):
    with patch("asyncio.create_task"):
        resp = app_client.post(
            "/import/playlist",
            json={"url": "https://music.apple.com/us/playlist/my-list/pl.abc"},
        )
    assert resp.status_code == 202
    assert resp.json()["service"] == "apple_music"


# ── POST /import/cancel/{job_id} ──────────────────────────────────────────────

def test_cancel_nonexistent_job_returns_404(app_client):
    resp = app_client.post("/import/cancel/no-such-job")
    assert resp.status_code == 404


def test_cancel_existing_job_returns_204(app_client):
    from models.import_job import ImportJob, QueueStatus
    import services.importer as imp

    now = datetime.now(timezone.utc)
    imp._jobs["job-cancel-1"] = ImportJob(
        id="job-cancel-1",
        source_url="https://open.spotify.com/playlist/x",
        service="spotify",
        playlist_name="Test",
        status=QueueStatus.RUNNING,
        created_at=now,
        updated_at=now,
    )
    with patch("services.importer._save_queue"):
        resp = app_client.post("/import/cancel/job-cancel-1")
    assert resp.status_code == 204


# ── POST /import/review/{job_id}/{item_id} ────────────────────────────────────

def test_review_nonexistent_returns_404(app_client):
    resp = app_client.post(
        "/import/review/no-job/no-item",
        json={"accept": True},
    )
    assert resp.status_code == 404


def test_review_accept_needs_review_item(app_client):
    from models.import_job import DownloadItem, DownloadItemStatus, ImportJob, QueueStatus
    import services.importer as imp

    now = datetime.now(timezone.utc)
    item = DownloadItem(
        id="item-review-1", job_id="job-review-1", title="T", artist="A",
        service="spotify", created_at=now, updated_at=now,
        status=DownloadItemStatus.NEEDS_REVIEW, confidence_score=0.70,
    )
    imp._jobs["job-review-1"] = ImportJob(
        id="job-review-1",
        source_url="https://open.spotify.com/playlist/x",
        service="spotify",
        playlist_name="Test",
        status=QueueStatus.RUNNING,
        created_at=now,
        updated_at=now,
        items=[item],
    )
    with patch("services.importer._save_queue"):
        resp = app_client.post(
            "/import/review/job-review-1/item-review-1",
            json={"accept": True},
        )
    assert resp.status_code == 200
    assert resp.json()["updated"] is True
    assert item.status == DownloadItemStatus.CONFIRMED


# ── Linked playlists ──────────────────────────────────────────────────────────

@pytest.fixture
def clean_linked(tmp_path):
    """Patch scheduler paths to use a clean temp directory."""
    pl_file = tmp_path / "linked_playlists.json"
    pl_file.write_text("[]")
    mock_sched = patch("services.scheduler._scheduler").__enter__()

    with patch("services.scheduler.LINKED_PLAYLISTS_PATH", pl_file), \
         patch("services.scheduler.DATA_PATH", str(tmp_path)):
        yield pl_file


def test_list_linked_playlists_empty(app_client, clean_linked):
    resp = app_client.get("/import/linked")
    assert resp.status_code == 200
    assert resp.json()["linked_playlists"] == []


def test_create_linked_playlist(app_client, clean_linked):
    from unittest.mock import MagicMock
    mock_sched = MagicMock()
    mock_sched.running = False

    with patch("services.scheduler._scheduler", mock_sched):
        resp = app_client.post("/import/linked", json={
            "source_url": "https://open.spotify.com/playlist/abc",
            "service": "spotify",
            "pixelpod_playlist_id": "pp-1",
            "playlist_name": "Chill Mix",
            "schedule": "nightly",
        })
    assert resp.status_code == 201
    data = resp.json()
    assert data["playlist_name"] == "Chill Mix"
    assert "id" in data


def test_delete_linked_playlist_nonexistent(app_client, clean_linked):
    from unittest.mock import MagicMock
    mock_sched = MagicMock()
    with patch("services.scheduler._scheduler", mock_sched):
        resp = app_client.delete("/import/linked/no-such-id")
    assert resp.status_code == 404


def test_delete_linked_playlist_success(app_client, clean_linked):
    from unittest.mock import MagicMock
    mock_sched = MagicMock()
    mock_sched.running = False
    mock_sched.get_job.return_value = None

    with patch("services.scheduler._scheduler", mock_sched):
        create_resp = app_client.post("/import/linked", json={
            "source_url": "https://open.spotify.com/playlist/abc",
            "service": "spotify",
            "pixelpod_playlist_id": "pp-2",
            "playlist_name": "Delete Me",
            "schedule": "manual",
        })
        pl_id = create_resp.json()["id"]

        delete_resp = app_client.delete(f"/import/linked/{pl_id}")
    assert delete_resp.status_code == 204
