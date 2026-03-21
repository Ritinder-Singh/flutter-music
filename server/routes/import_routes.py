from fastapi import APIRouter, HTTPException
from pydantic import BaseModel

from models.import_job import ImportJob
from services.importer import cancel_job, create_import_job, get_all_jobs, retry_item, review_item
from services.scheduler import (
    add_linked_playlist,
    load_linked_playlists,
    remove_linked_playlist,
)

router = APIRouter(prefix="/import", tags=["import"])


class ImportRequest(BaseModel):
    url: str
    link: bool = False  # if True, also save as a linked playlist for auto-sync


class ReviewRequest(BaseModel):
    accept: bool


class LinkedPlaylistRequest(BaseModel):
    source_url: str
    service: str
    pixelpod_playlist_id: str
    playlist_name: str
    schedule: str = "nightly"  # nightly | weekly | manual


@router.post("/playlist", response_model=ImportJob, status_code=202)
async def import_playlist(body: ImportRequest):
    """Start an import job for a Spotify, YouTube Music, or Apple Music URL."""
    try:
        job = await create_import_job(body.url)
        return job
    except ValueError as exc:
        raise HTTPException(status_code=422, detail=str(exc)) from exc


@router.get("/queue")
def get_queue():
    """Return the full import queue — all jobs and their download items."""
    return {"jobs": get_all_jobs()}


@router.post("/cancel/{job_id}", status_code=204)
def cancel_import(job_id: str):
    """Cancel a queued or running import job."""
    if not cancel_job(job_id):
        raise HTTPException(status_code=404, detail="Job not found")


@router.post("/retry/{job_id}/{item_id}", status_code=202)
def retry_download(job_id: str, item_id: str):
    """Retry a failed or rejected download item."""
    if not retry_item(job_id, item_id):
        raise HTTPException(status_code=404, detail="Job or item not found, or not in a retryable state")
    return {"queued": True}


@router.post("/review/{job_id}/{item_id}")
def review_download(job_id: str, item_id: str, body: ReviewRequest):
    """Accept or reject a low-confidence match in the review queue."""
    if not review_item(job_id, item_id, body.accept):
        raise HTTPException(status_code=404, detail="Job or item not found, or not in needs_review state")
    return {"updated": True}


# ── Linked playlists (auto-sync registry) ─────────────────────────────────────

@router.get("/linked")
def list_linked_playlists():
    """List all linked playlists registered for auto-sync."""
    return {"linked_playlists": load_linked_playlists()}


@router.post("/linked", status_code=201)
def create_linked_playlist(body: LinkedPlaylistRequest):
    """Register a source playlist URL for nightly auto-sync."""
    pl = add_linked_playlist(
        source_url=body.source_url,
        service=body.service,
        pixelpod_playlist_id=body.pixelpod_playlist_id,
        playlist_name=body.playlist_name,
        schedule=body.schedule,
    )
    return pl


@router.delete("/linked/{pl_id}", status_code=204)
def delete_linked_playlist(pl_id: str):
    """Remove a linked playlist from the auto-sync registry."""
    if not remove_linked_playlist(pl_id):
        raise HTTPException(status_code=404, detail="Linked playlist not found")
