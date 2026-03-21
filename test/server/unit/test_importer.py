"""
Unit tests for services/importer.py — job queue logic, service detection,
duplicate detection, cancel/retry/review operations.
"""
import asyncio
from datetime import datetime, timezone
from unittest.mock import patch

import pytest


def _reset_jobs():
    """Clear the in-memory job store between tests."""
    import services.importer as imp
    imp._jobs.clear()
    imp._semaphore = None


@pytest.fixture(autouse=True)
def clear_jobs():
    _reset_jobs()
    yield
    _reset_jobs()


# ── _detect_service ───────────────────────────────────────────────────────────

def test_detect_spotify_playlist():
    from services.importer import _detect_service
    assert _detect_service("https://open.spotify.com/playlist/abc123") == "spotify"


def test_detect_spotify_album():
    from services.importer import _detect_service
    assert _detect_service("https://open.spotify.com/album/xyz") == "spotify"


def test_detect_youtube_music():
    from services.importer import _detect_service
    assert _detect_service("https://music.youtube.com/playlist?list=PLabc") == "youtube_music"


def test_detect_youtube_playlist():
    from services.importer import _detect_service
    assert _detect_service("https://www.youtube.com/playlist?list=PLabc") == "youtube_music"


def test_detect_apple_music():
    from services.importer import _detect_service
    assert _detect_service("https://music.apple.com/us/playlist/my-playlist/pl.abc") == "apple_music"


def test_detect_unknown_raises():
    from services.importer import _detect_service
    with pytest.raises(ValueError, match="Unrecognised"):
        _detect_service("https://soundcloud.com/artist/track")


# ── _is_duplicate ─────────────────────────────────────────────────────────────

def test_is_duplicate_by_isrc(music_dir):
    with patch("services.importer.LIBRARY_PATH", str(music_dir)):
        with patch("services.importer.get_library") as mock_lib:
            mock_lib.return_value = [
                {"title": "Hello", "artist": "World", "isrc": "USABC1234567"}
            ]
            from services.importer import _is_duplicate
            assert _is_duplicate("Something Else", "Other Artist", "USABC1234567") is True


def test_is_duplicate_by_title_artist(music_dir):
    with patch("services.importer.get_library") as mock_lib:
        mock_lib.return_value = [
            {"title": "Hello", "artist": "World", "isrc": None}
        ]
        from services.importer import _is_duplicate
        assert _is_duplicate("hello", "world", None) is True


def test_is_not_duplicate(music_dir):
    with patch("services.importer.get_library") as mock_lib:
        mock_lib.return_value = [
            {"title": "Hello", "artist": "World", "isrc": "USABC1234567"}
        ]
        from services.importer import _is_duplicate
        assert _is_duplicate("Different Song", "Different Artist", "USXYZ9999999") is False


# ── cancel_job ────────────────────────────────────────────────────────────────

def test_cancel_job_unknown_returns_false():
    from services.importer import cancel_job
    with patch("services.importer._save_queue"):
        assert cancel_job("nonexistent-id") is False


def test_cancel_job_marks_pending_items_cancelled():
    from services.importer import cancel_job
    from models.import_job import DownloadItem, DownloadItemStatus, ImportJob, QueueStatus
    import services.importer as imp

    now = datetime.now(timezone.utc)
    item = DownloadItem(
        id="item-1", job_id="job-1", title="T", artist="A",
        service="spotify", created_at=now, updated_at=now,
        status=DownloadItemStatus.PENDING,
    )
    job = ImportJob(
        id="job-1", source_url="https://open.spotify.com/playlist/x",
        service="spotify", playlist_name="Test",
        status=QueueStatus.RUNNING, created_at=now, updated_at=now,
        items=[item],
    )
    imp._jobs["job-1"] = job

    with patch("services.importer._save_queue"):
        result = cancel_job("job-1")

    assert result is True
    assert job.status == QueueStatus.CANCELLED
    assert item.status == DownloadItemStatus.CANCELLED


# ── retry_item ────────────────────────────────────────────────────────────────

def test_retry_item_unknown_job_returns_false():
    from services.importer import retry_item
    assert retry_item("no-job", "no-item") is False


def test_retry_item_confirmed_item_returns_false():
    from services.importer import retry_item
    from models.import_job import DownloadItem, DownloadItemStatus, ImportJob, QueueStatus
    import services.importer as imp

    now = datetime.now(timezone.utc)
    item = DownloadItem(
        id="item-1", job_id="job-1", title="T", artist="A",
        service="spotify", created_at=now, updated_at=now,
        status=DownloadItemStatus.CONFIRMED,
    )
    imp._jobs["job-1"] = ImportJob(
        id="job-1", source_url="https://open.spotify.com/playlist/x",
        service="spotify", playlist_name="Test",
        status=QueueStatus.COMPLETED, created_at=now, updated_at=now,
        items=[item],
    )
    assert retry_item("job-1", "item-1") is False


def test_retry_item_failed_requeues():
    from services.importer import retry_item
    from models.import_job import DownloadItem, DownloadItemStatus, ImportJob, QueueStatus
    import services.importer as imp

    now = datetime.now(timezone.utc)
    item = DownloadItem(
        id="item-1", job_id="job-1", title="T", artist="A",
        service="spotify", created_at=now, updated_at=now,
        status=DownloadItemStatus.FAILED, error="Network error",
    )
    imp._jobs["job-1"] = ImportJob(
        id="job-1", source_url="https://open.spotify.com/playlist/x",
        service="spotify", playlist_name="Test",
        status=QueueStatus.FAILED, created_at=now, updated_at=now,
        items=[item],
    )

    with patch("services.importer._save_queue"), \
         patch("asyncio.create_task"):
        result = retry_item("job-1", "item-1")

    assert result is True
    assert item.status == DownloadItemStatus.PENDING
    assert item.error is None


# ── review_item ───────────────────────────────────────────────────────────────

def test_review_item_accept():
    from services.importer import review_item
    from models.import_job import DownloadItem, DownloadItemStatus, ImportJob, QueueStatus
    import services.importer as imp

    now = datetime.now(timezone.utc)
    item = DownloadItem(
        id="item-1", job_id="job-1", title="T", artist="A",
        service="spotify", created_at=now, updated_at=now,
        status=DownloadItemStatus.NEEDS_REVIEW, confidence_score=0.65,
    )
    imp._jobs["job-1"] = ImportJob(
        id="job-1", source_url="https://open.spotify.com/playlist/x",
        service="spotify", playlist_name="Test",
        status=QueueStatus.RUNNING, created_at=now, updated_at=now,
        items=[item],
    )

    with patch("services.importer._save_queue"):
        result = review_item("job-1", "item-1", accept=True)

    assert result is True
    assert item.status == DownloadItemStatus.CONFIRMED


def test_review_item_reject():
    from services.importer import review_item
    from models.import_job import DownloadItem, DownloadItemStatus, ImportJob, QueueStatus
    import services.importer as imp

    now = datetime.now(timezone.utc)
    item = DownloadItem(
        id="item-1", job_id="job-1", title="T", artist="A",
        service="spotify", created_at=now, updated_at=now,
        status=DownloadItemStatus.NEEDS_REVIEW, confidence_score=0.62,
    )
    imp._jobs["job-1"] = ImportJob(
        id="job-1", source_url="https://open.spotify.com/playlist/x",
        service="spotify", playlist_name="Test",
        status=QueueStatus.RUNNING, created_at=now, updated_at=now,
        items=[item],
    )

    with patch("services.importer._save_queue"):
        result = review_item("job-1", "item-1", accept=False)

    assert result is True
    assert item.status == DownloadItemStatus.FAILED
    assert "Rejected" in item.error


def test_review_item_wrong_state_returns_false():
    from services.importer import review_item
    from models.import_job import DownloadItem, DownloadItemStatus, ImportJob, QueueStatus
    import services.importer as imp

    now = datetime.now(timezone.utc)
    item = DownloadItem(
        id="item-1", job_id="job-1", title="T", artist="A",
        service="spotify", created_at=now, updated_at=now,
        status=DownloadItemStatus.CONFIRMED,
    )
    imp._jobs["job-1"] = ImportJob(
        id="job-1", source_url="https://open.spotify.com/playlist/x",
        service="spotify", playlist_name="Test",
        status=QueueStatus.COMPLETED, created_at=now, updated_at=now,
        items=[item],
    )
    assert review_item("job-1", "item-1", accept=True) is False


# ── load_queue ────────────────────────────────────────────────────────────────

def test_load_queue_nonexistent_file_is_noop(tmp_path):
    from services.importer import load_queue
    import services.importer as imp

    with patch("services.importer.QUEUE_PATH", tmp_path / "no_queue.json"):
        load_queue()
    assert imp._jobs == {}


def test_load_queue_marks_in_flight_as_failed(tmp_path):
    from services.importer import load_queue
    from models.import_job import DownloadItem, DownloadItemStatus, ImportJob, QueueStatus
    import services.importer as imp
    import json

    now = datetime.now(timezone.utc)
    item = DownloadItem(
        id="item-1", job_id="job-1", title="T", artist="A",
        service="spotify", created_at=now, updated_at=now,
        status=DownloadItemStatus.DOWNLOADING,
    )
    job = ImportJob(
        id="job-1", source_url="https://open.spotify.com/playlist/x",
        service="spotify", playlist_name="Test",
        status=QueueStatus.RUNNING, created_at=now, updated_at=now,
        items=[item],
    )
    queue_file = tmp_path / "queue.json"
    queue_file.write_text(json.dumps({"job-1": job.model_dump(mode="json")}, default=str))

    with patch("services.importer.QUEUE_PATH", queue_file):
        load_queue()

    assert imp._jobs["job-1"].items[0].status == DownloadItemStatus.FAILED
    assert "restart" in imp._jobs["job-1"].items[0].error.lower()
