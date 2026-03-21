from typing import List, Optional

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel

from services import sync_service

router = APIRouter(prefix="/sync", tags=["sync"])


class SyncRequest(BaseModel):
    playlist_ids: Optional[List[str]] = None  # None = sync entire library
    dry_run: bool = False                      # simulate without writing to iPod


@router.get("/status")
def get_sync_status():
    """
    Returns iPod connection info and the current/last sync job status.
    Intended to be polled by the Flutter app (every ~1s during a sync).
    """
    status = sync_service.get_status()
    return {
        "status": status.status,
        "simulation_mode": status.simulation_mode,
        "ipod_connected": status.ipod_connected,
        "ipod_mount": status.ipod_mount,
        "ipod_free_bytes": status.ipod_free_bytes,
        "ipod_total_bytes": status.ipod_total_bytes,
        "total": status.total,
        "processed": status.processed,
        "progress_pct": status.progress_pct,
        "current_track": status.current_track,
        "added": status.added,
        "skipped": status.skipped,
        "removed": status.removed,
        "errors": status.errors,
    }


@router.post("/start", status_code=202)
def start_sync(body: SyncRequest):
    """
    Start an iPod sync job in the background.
    Returns 409 if a sync is already running.
    """
    started = sync_service.start_sync(
        playlist_ids=body.playlist_ids,
        dry_run=body.dry_run,
    )
    if not started:
        raise HTTPException(status_code=409, detail="A sync is already running")
    return {"status": "started"}


@router.post("/cancel")
def cancel_sync():
    """Signal the running sync to stop after the current track."""
    cancelled = sync_service.cancel_sync()
    if not cancelled:
        raise HTTPException(status_code=409, detail="No sync is running")
    return {"status": "cancelling"}
