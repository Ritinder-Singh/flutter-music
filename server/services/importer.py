"""
Background download job queue for the music import pipeline.

Supports Spotify, YouTube Music, and Apple Music source URLs.
Jobs are persisted to data/queue.json so they survive server restarts.
"""

import asyncio
import json
import os
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Optional

from models.import_job import DownloadItem, DownloadItemStatus, ImportJob, QueueStatus
from models.playlist import Playlist
from services.scanner import get_library, invalidate_cache, scan_track
from services.storage import put_playlist
from services.streaming_auth import get_spotify_client, get_ytdlp_cookie_args
from services.verifier import compare_fingerprints, fingerprint_file, fingerprint_url_preview

LIBRARY_PATH = os.getenv("LIBRARY_PATH", os.path.expanduser("~/Music"))
DATA_PATH = os.getenv("DATA_PATH", os.path.expanduser("~/.pixelpod"))
QUEUE_PATH = Path(DATA_PATH) / "queue.json"
MAX_CONCURRENT = int(os.getenv("MAX_CONCURRENT_DOWNLOADS", "2"))

CONFIDENCE_CONFIRMED = 0.80
CONFIDENCE_REVIEW = 0.60

_jobs: dict[str, ImportJob] = {}
_semaphore: Optional[asyncio.Semaphore] = None


def _get_semaphore() -> asyncio.Semaphore:
    global _semaphore
    if _semaphore is None:
        _semaphore = asyncio.Semaphore(MAX_CONCURRENT)
    return _semaphore


# ── Persistence ───────────────────────────────────────────────────────────────

def _save_queue() -> None:
    Path(DATA_PATH).mkdir(parents=True, exist_ok=True)
    data = {job_id: job.model_dump(mode="json") for job_id, job in _jobs.items()}
    QUEUE_PATH.write_text(json.dumps(data, default=str))


def load_queue() -> None:
    """Load queue from disk at startup. Called once from FastAPI lifespan."""
    if not QUEUE_PATH.exists():
        return
    try:
        data = json.loads(QUEUE_PATH.read_text())
        for job_id, job_data in data.items():
            _jobs[job_id] = ImportJob(**job_data)
        # Reset mid-flight items and resume any jobs that still have pending work
        for job in _jobs.values():
            for item in job.items:
                if item.status in (DownloadItemStatus.DOWNLOADING, DownloadItemStatus.VERIFYING):
                    item.status = DownloadItemStatus.PENDING
                    item.error = None
            has_pending = any(i.status == DownloadItemStatus.PENDING for i in job.items)
            if job.status == QueueStatus.RUNNING and has_pending:
                # Will be resumed via asyncio.create_task once the event loop is ready
                job.status = QueueStatus.PENDING
    except Exception:
        pass


async def resume_interrupted_jobs() -> None:
    """Re-queue any jobs that were running when the server last shut down.
    Called from FastAPI lifespan after the event loop is running."""
    for job in list(_jobs.values()):
        if job.status == QueueStatus.PENDING and any(
            i.status == DownloadItemStatus.PENDING for i in job.items
        ):
            asyncio.create_task(_run_job(job.id))


# ── Public API ────────────────────────────────────────────────────────────────

def get_all_jobs() -> list[ImportJob]:
    return list(_jobs.values())


def get_job(job_id: str) -> Optional[ImportJob]:
    return _jobs.get(job_id)


def cancel_job(job_id: str) -> bool:
    job = _jobs.get(job_id)
    if not job:
        return False
    job.status = QueueStatus.CANCELLED
    for item in job.items:
        if item.status == DownloadItemStatus.PENDING:
            item.status = DownloadItemStatus.CANCELLED
    job.updated_at = datetime.now(timezone.utc)
    _save_queue()
    return True


def retry_item(job_id: str, item_id: str) -> bool:
    job = _jobs.get(job_id)
    if not job:
        return False
    item = next((i for i in job.items if i.id == item_id), None)
    if not item or item.status not in (DownloadItemStatus.FAILED, DownloadItemStatus.NEEDS_REVIEW):
        return False
    item.status = DownloadItemStatus.PENDING
    item.error = None
    item.confidence_score = None
    if job.status in (QueueStatus.COMPLETED, QueueStatus.FAILED, QueueStatus.CANCELLED):
        job.status = QueueStatus.RUNNING
    _save_queue()
    asyncio.create_task(_process_item(job_id, item_id))
    return True


def review_item(job_id: str, item_id: str, accept: bool) -> bool:
    job = _jobs.get(job_id)
    if not job:
        return False
    item = next((i for i in job.items if i.id == item_id), None)
    if not item or item.status != DownloadItemStatus.NEEDS_REVIEW:
        return False
    item.status = DownloadItemStatus.CONFIRMED if accept else DownloadItemStatus.FAILED
    if not accept:
        item.error = "Rejected by user review"
    item.updated_at = datetime.now(timezone.utc)
    _save_queue()
    return True


def _detect_service(url: str) -> str:
    if "spotify.com" in url:
        return "spotify"
    if "music.youtube.com" in url or "youtube.com" in url or "youtu.be" in url:
        return "youtube_music"
    if "music.apple.com" in url:
        return "apple_music"
    raise ValueError(f"Unrecognised streaming URL: {url}")


async def create_import_job(source_url: str) -> ImportJob:
    service = _detect_service(source_url)
    now = datetime.now(timezone.utc)
    job = ImportJob(
        id=str(uuid.uuid4()),
        source_url=source_url,
        service=service,
        playlist_name="Importing…",
        status=QueueStatus.PENDING,
        created_at=now,
        updated_at=now,
    )
    _jobs[job.id] = job
    _save_queue()
    asyncio.create_task(_run_job(job.id))
    return job


# ── Job runner ────────────────────────────────────────────────────────────────

async def _run_job(job_id: str) -> None:
    job = _jobs.get(job_id)
    if not job:
        return
    try:
        job.status = QueueStatus.RUNNING
        job.updated_at = datetime.now(timezone.utc)
        _save_queue()

        if job.service == "spotify":
            await _fetch_spotify_tracks(job)
        elif job.service == "youtube_music":
            await _fetch_youtube_tracks(job)
        elif job.service == "apple_music":
            await _fetch_apple_music_tracks(job)

        await asyncio.gather(*[_process_item(job.id, item.id) for item in job.items])

        failed = sum(1 for i in job.items if i.status == DownloadItemStatus.FAILED)
        job.status = QueueStatus.FAILED if failed == len(job.items) > 0 else QueueStatus.COMPLETED

        # Persist a playlist from the confirmed tracks so it appears in the Playlists tab
        if not job.playlist_id:
            track_ids = [
                i.track_id for i in job.items
                if i.status == DownloadItemStatus.CONFIRMED and i.track_id
            ]
            if track_ids:
                now = datetime.now(timezone.utc)
                playlist = Playlist(
                    id=str(uuid.uuid4()),
                    name=job.playlist_name,
                    track_ids=track_ids,
                    created_at=now,
                    updated_at=now,
                )
                put_playlist(playlist)
                job.playlist_id = playlist.id
    except Exception as exc:
        job.status = QueueStatus.FAILED
        job.updated_at = datetime.now(timezone.utc)
    finally:
        job.updated_at = datetime.now(timezone.utc)
        _save_queue()


# ── Service-specific track fetchers ──────────────────────────────────────────

async def _fetch_spotify_tracks(job: ImportJob) -> None:
    sp = get_spotify_client()
    if sp is None:
        raise RuntimeError("Spotify not authenticated — complete OAuth at /auth/spotify/authorize")

    url = job.source_url
    tracks_raw = []
    playlist_name = "Spotify Import"
    now = datetime.now(timezone.utc)

    if "/playlist/" in url:
        pid = url.split("/playlist/")[1].split("?")[0]
        result = sp.playlist(pid)
        playlist_name = result["name"]
        page = result["tracks"]
        while page:
            tracks_raw += [item["track"] for item in page["items"] if item["track"]]
            page = sp.next(page) if page["next"] else None
    elif "/album/" in url:
        aid = url.split("/album/")[1].split("?")[0]
        result = sp.album(aid)
        playlist_name = result["name"]
        page = result["tracks"]
        while page:
            tracks_raw += page["items"]
            page = sp.next(page) if page["next"] else None
    else:
        # Liked Songs
        playlist_name = "Liked Songs"
        page = sp.current_user_saved_tracks(limit=50)
        while page:
            tracks_raw += [item["track"] for item in page["items"] if item["track"]]
            page = sp.next(page) if page["next"] else None

    job.playlist_name = playlist_name
    for raw in tracks_raw:
        if not raw:
            continue
        artists = ", ".join(a["name"] for a in raw.get("artists", []))
        job.items.append(DownloadItem(
            id=str(uuid.uuid4()),
            job_id=job.id,
            title=raw["name"],
            artist=artists,
            isrc=raw.get("external_ids", {}).get("isrc"),
            source_url=raw.get("preview_url"),
            service="spotify",
            created_at=now,
            updated_at=now,
        ))
    job.total_tracks = len(job.items)
    _save_queue()


async def _fetch_youtube_tracks(job: ImportJob) -> None:
    cookie_args = get_ytdlp_cookie_args()
    cmd = ["yt-dlp", "--flat-playlist", "--dump-json"] + cookie_args + [job.source_url]
    proc = await asyncio.create_subprocess_exec(
        *cmd,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )
    stdout, _ = await proc.communicate()

    playlist_name = "YouTube Music Import"
    now = datetime.now(timezone.utc)
    for line in stdout.decode().splitlines():
        try:
            entry = json.loads(line)
        except json.JSONDecodeError:
            continue
        if entry.get("_type") == "playlist":
            playlist_name = entry.get("title", playlist_name)
            continue
        job.items.append(DownloadItem(
            id=str(uuid.uuid4()),
            job_id=job.id,
            title=entry.get("title", "Unknown"),
            artist=entry.get("uploader") or entry.get("channel", "Unknown"),
            source_url=entry.get("url") or entry.get("webpage_url"),
            service="youtube_music",
            created_at=now,
            updated_at=now,
        ))

    job.playlist_name = playlist_name
    job.total_tracks = len(job.items)
    _save_queue()


async def _fetch_apple_music_tracks(job: ImportJob) -> None:
    """
    Apple Music share URLs don't have a public playlist API without MusicKit auth.
    For now the URL is stored and individual track search via iTunes Search API
    is supported when the playlist ID can be resolved.
    """
    job.playlist_name = "Apple Music Import"
    job.total_tracks = 0
    _save_queue()


# ── Item processor ────────────────────────────────────────────────────────────

async def _process_item(job_id: str, item_id: str) -> None:
    job = _jobs.get(job_id)
    if not job:
        return
    item = next((i for i in job.items if i.id == item_id), None)
    if not item or item.status != DownloadItemStatus.PENDING:
        return

    async with _get_semaphore():
        try:
            if _is_duplicate(item.title, item.artist, item.isrc):
                item.status = DownloadItemStatus.SKIPPED
                item.updated_at = datetime.now(timezone.utc)
                _save_queue()
                return

            item.status = DownloadItemStatus.DOWNLOADING
            item.updated_at = datetime.now(timezone.utc)
            _save_queue()

            dest_path = await _download_item(item)
            if dest_path is None:
                item.status = DownloadItemStatus.FAILED
                item.error = "Download produced no output file"
                item.updated_at = datetime.now(timezone.utc)
                _save_queue()
                return

            item.status = DownloadItemStatus.VERIFYING
            item.updated_at = datetime.now(timezone.utc)
            _save_queue()

            score = await _verify_item(item, dest_path)
            track = scan_track(dest_path)
            if track is None:
                try:
                    os.remove(dest_path)
                except OSError:
                    pass
                item.status = DownloadItemStatus.FAILED
                item.error = "Downloaded file could not be parsed as audio"
                item.updated_at = datetime.now(timezone.utc)
                _save_queue()
                return

            invalidate_cache()
            item.track_id = track["id"]
            if score is None or score >= CONFIDENCE_CONFIRMED:
                item.status = DownloadItemStatus.CONFIRMED
            elif score >= CONFIDENCE_REVIEW:
                item.status = DownloadItemStatus.NEEDS_REVIEW
                item.confidence_score = score
            else:
                item.status = DownloadItemStatus.NEEDS_REVIEW
                item.confidence_score = score
                item.error = f"Low confidence match ({score:.0%}) — please verify manually"
        except Exception as exc:
            item.status = DownloadItemStatus.FAILED
            item.error = str(exc)
        finally:
            item.updated_at = datetime.now(timezone.utc)
            _save_queue()


def _is_duplicate(title: str, artist: str, isrc: Optional[str]) -> bool:
    tracks = get_library(LIBRARY_PATH)
    if isrc and any(t.get("isrc") == isrc for t in tracks):
        return True
    t_lower, a_lower = title.lower(), artist.lower()
    return any(
        t.get("title", "").lower() == t_lower and t.get("artist", "").lower() == a_lower
        for t in tracks
    )


async def _download_item(item: DownloadItem) -> Optional[str]:
    """Download a single track. Returns the path of the downloaded file or None."""
    import tempfile, shutil
    cookie_args = get_ytdlp_cookie_args()

    if item.source_url and ("youtube.com" in item.source_url or "youtu.be" in item.source_url):
        target = item.source_url
    else:
        target = f"ytsearch1:{item.title} {item.artist}"

    # Download to an isolated temp dir to avoid races between concurrent downloads
    tmp_dir = tempfile.mkdtemp(prefix="pixelpod_dl_")
    try:
        cmd = [
            "yt-dlp",
            "--extract-audio",
            "--audio-format", "m4a",
            "--audio-quality", "0",
            "--no-playlist",
            "--embed-metadata",
            "--embed-thumbnail",
            "--output", os.path.join(tmp_dir, "%(title)s.%(ext)s"),
        ] + cookie_args + [target]

        proc = await asyncio.create_subprocess_exec(
            *cmd,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE,
        )
        try:
            await asyncio.wait_for(proc.communicate(), timeout=300)
        except asyncio.TimeoutError:
            proc.kill()
            return None

        if proc.returncode != 0:
            return None

        # Find the downloaded file in the isolated temp dir
        for ext in ("*.m4a", "*.mp3", "*.opus", "*.ogg"):
            files = list(Path(tmp_dir).glob(ext))
            if files:
                dest = os.path.join(LIBRARY_PATH, files[0].name)
                shutil.move(str(files[0]), dest)
                return dest
        return None
    except FileNotFoundError:
        return None
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)


async def _verify_item(item: DownloadItem, dest_path: str) -> Optional[float]:
    """Return fingerprint similarity score, or None if verification is skipped."""
    # YouTube Music: URL is authoritative, no verification needed
    if item.service == "youtube_music":
        return None
    if not item.source_url:
        return None

    loop = asyncio.get_event_loop()
    reference_fp = await loop.run_in_executor(None, fingerprint_url_preview, item.source_url)
    if reference_fp is None:
        return None

    downloaded_fp = await loop.run_in_executor(None, fingerprint_file, dest_path)
    if downloaded_fp is None:
        return None

    return compare_fingerprints(reference_fp, downloaded_fp)
