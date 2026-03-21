import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, HTTPException

from models.playlist import Playlist, PlaylistCreate, PlaylistUpdate
from services import storage

router = APIRouter(prefix="/playlists", tags=["playlists"])


@router.get("", response_model=list[Playlist])
def get_playlists():
    """Return all playlists."""
    playlists = storage.load_playlists()
    return [Playlist(**p) for p in playlists.values()]


@router.post("", response_model=Playlist, status_code=201)
def create_playlist(body: PlaylistCreate):
    """Create a new playlist."""
    now = datetime.now(timezone.utc)
    playlist = Playlist(
        id=str(uuid.uuid4()),
        name=body.name,
        track_ids=body.track_ids,
        created_at=now,
        updated_at=now,
    )
    storage.put_playlist(playlist)
    return playlist


@router.get("/{playlist_id}", response_model=Playlist)
def get_playlist(playlist_id: str):
    """Return a single playlist by ID."""
    data = storage.get_playlist(playlist_id)
    if not data:
        raise HTTPException(status_code=404, detail="Playlist not found")
    return Playlist(**data)


@router.put("/{playlist_id}", response_model=Playlist)
def update_playlist(playlist_id: str, body: PlaylistUpdate):
    """Update a playlist's name or track list."""
    data = storage.get_playlist(playlist_id)
    if not data:
        raise HTTPException(status_code=404, detail="Playlist not found")
    existing = Playlist(**data)
    updated = existing.model_copy(update={
        "name": body.name if body.name is not None else existing.name,
        "track_ids": body.track_ids if body.track_ids is not None else existing.track_ids,
        "updated_at": datetime.now(timezone.utc),
    })
    storage.put_playlist(updated)
    return updated


@router.delete("/{playlist_id}", status_code=204)
def delete_playlist(playlist_id: str):
    """Delete a playlist."""
    if not storage.delete_playlist(playlist_id):
        raise HTTPException(status_code=404, detail="Playlist not found")
