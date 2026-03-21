import asyncio
import os
from typing import Optional

import aiofiles
import mutagen
from fastapi import APIRouter, File, HTTPException, Query, UploadFile
from fastapi.responses import FileResponse, Response
from mutagen.easyid3 import EasyID3

from models.track import Album, Artist, Track, TrackUpdate
from services.retagger import get_retag_status, retag_library

# Register ISRC as a writable EasyID3 key (maps to ID3 TSRC frame) so the
# PATCH endpoint can write it for MP3 files the same way as other tags.
try:
    EasyID3.RegisterTextKey('isrc', 'TSRC')
except Exception:
    pass  # already registered (harmless)
from services.scanner import get_library as scanner_get_library, invalidate_cache, scan_track, _file_id

router = APIRouter(prefix="/library", tags=["library"])

LIBRARY_PATH = os.getenv("LIBRARY_PATH", os.path.expanduser("~/Music"))

_ALLOWED_EXTENSIONS = {".mp3", ".flac", ".m4a", ".ogg", ".wav", ".aac"}

_MIME_TYPES = {
    ".mp3": "audio/mpeg",
    ".flac": "audio/flac",
    ".m4a": "audio/mp4",
    ".ogg": "audio/ogg",
    ".wav": "audio/wav",
    ".aac": "audio/aac",
}


def _get_tracks() -> list[dict]:
    return scanner_get_library(LIBRARY_PATH)


def _strip_art(track_dict: dict) -> Track:
    return Track(**{k: v for k, v in track_dict.items() if k != "_art"})


@router.get("", response_model=list[Track])
def get_library(
    sort: str = Query("title", enum=["title", "artist", "album", "duration"]),
    limit: int = Query(200, ge=1, le=1000),
    offset: int = Query(0, ge=0),
):
    """Return all tracks in the library. Excludes embedded album art."""
    tracks = _get_tracks()
    tracks = sorted(tracks, key=lambda t: (t.get(sort) or "").lower())
    page = tracks[offset : offset + limit]
    return [_strip_art(t) for t in page]


@router.get("/search", response_model=list[Track])
def search_library(q: str = Query(..., min_length=1)):
    """Case-insensitive search across title, artist, and album."""
    q_lower = q.lower()
    results = [
        t for t in _get_tracks()
        if q_lower in t.get("title", "").lower()
        or q_lower in t.get("artist", "").lower()
        or q_lower in t.get("album", "").lower()
    ]
    return [_strip_art(t) for t in results]


@router.get("/albums", response_model=list[Album])
def get_albums():
    """Return all albums grouped from the library."""
    seen: dict[str, dict] = {}
    for t in _get_tracks():
        key = (t["album"], t["artist"])
        if key not in seen:
            seen[key] = {"name": t["album"], "artist": t["artist"], "track_count": 0, "year": t.get("year")}
        seen[key]["track_count"] += 1
    return sorted(seen.values(), key=lambda a: a["name"].lower())


@router.get("/artists", response_model=list[Artist])
def get_artists():
    """Return all artists grouped from the library."""
    seen: dict[str, dict] = {}
    for t in _get_tracks():
        name = t["artist"]
        if name not in seen:
            seen[name] = {"name": name, "album_count": 0, "track_count": 0}
        seen[name]["track_count"] += 1
    album_sets: dict[str, set] = {}
    for t in _get_tracks():
        album_sets.setdefault(t["artist"], set()).add(t["album"])
    for name, albums in album_sets.items():
        if name in seen:
            seen[name]["album_count"] = len(albums)
    return sorted(seen.values(), key=lambda a: a["name"].lower())


@router.get("/track/{track_id}/art")
def get_track_art(track_id: str):
    """Return the embedded album art for a track as image/jpeg."""
    track = next((t for t in _get_tracks() if t["id"] == track_id), None)
    if not track:
        raise HTTPException(status_code=404, detail="Track not found")
    art = track.get("_art")
    if not art:
        raise HTTPException(status_code=404, detail="No album art for this track")
    import base64
    return Response(content=base64.b64decode(art), media_type="image/jpeg")


@router.get("/track/{track_id}/stream")
def stream_track(track_id: str):
    """Stream the raw audio file."""
    track = next((t for t in _get_tracks() if t["id"] == track_id), None)
    if not track:
        raise HTTPException(status_code=404, detail="Track not found")
    file_path = track["file_path"]
    if not os.path.exists(file_path):
        raise HTTPException(status_code=404, detail="Audio file not found on disk")
    mime = _MIME_TYPES.get(os.path.splitext(file_path)[1].lower(), "audio/mpeg")
    return FileResponse(
        file_path,
        media_type=mime,
        filename=os.path.basename(file_path),
        headers={"Accept-Ranges": "bytes"},
    )


@router.post("/upload", status_code=201, response_model=Track)
async def upload_track(file: UploadFile = File(...)):
    """Upload an audio file to the library. Streams in 1 MB chunks to avoid memory pressure."""
    filename = file.filename or ""
    ext = os.path.splitext(filename)[1].lower()
    if ext not in _ALLOWED_EXTENSIONS:
        raise HTTPException(status_code=415, detail=f"Unsupported file type '{ext}'. Allowed: {sorted(_ALLOWED_EXTENSIONS)}")

    dest = os.path.join(LIBRARY_PATH, filename)
    if os.path.exists(dest):
        raise HTTPException(status_code=409, detail=f"File '{filename}' already exists in library")

    try:
        async with aiofiles.open(dest, "wb") as out:
            while chunk := await file.read(1024 * 1024):
                await out.write(chunk)
    except OSError as exc:
        raise HTTPException(status_code=500, detail=f"Failed to write file: {exc}") from exc

    track = scan_track(dest)
    if track is None:
        try:
            os.remove(dest)
        except OSError:
            pass
        raise HTTPException(status_code=422, detail="Uploaded file could not be parsed as audio")

    invalidate_cache()
    return _strip_art(track)


@router.delete("/track/{track_id}", status_code=204)
def delete_track(track_id: str):
    """Permanently delete a track from the library."""
    track = next((t for t in _get_tracks() if t["id"] == track_id), None)
    if not track:
        raise HTTPException(status_code=404, detail="Track not found")
    try:
        os.remove(track["file_path"])
    except FileNotFoundError:
        pass  # already gone — still invalidate cache and return 204
    except OSError as exc:
        raise HTTPException(status_code=500, detail=f"Failed to delete file: {exc}") from exc
    invalidate_cache()
    return Response(status_code=204)


@router.patch("/track/{track_id}", response_model=Track)
def update_track_metadata(track_id: str, update: TrackUpdate):
    """Edit track metadata (title, artist, album, year) in-place via mutagen."""
    track = next((t for t in _get_tracks() if t["id"] == track_id), None)
    if not track:
        raise HTTPException(status_code=404, detail="Track not found")
    file_path = track["file_path"]

    try:
        easy = mutagen.File(file_path, easy=True)
        if easy is None:
            raise HTTPException(status_code=422, detail="Audio file could not be opened for metadata editing")
        if update.title is not None:
            easy["title"] = update.title
        if update.artist is not None:
            easy["artist"] = update.artist
        if update.album is not None:
            easy["album"] = update.album
        if update.year is not None:
            easy["date"] = str(update.year)
        if update.isrc is not None:
            try:
                easy["isrc"] = update.isrc
            except (KeyError, ValueError):
                pass  # format doesn't support isrc tag — skip silently
        easy.save()
    except HTTPException:
        raise
    except mutagen.MutagenError as exc:
        raise HTTPException(status_code=422, detail=f"Metadata write failed: {exc}") from exc
    except OSError as exc:
        raise HTTPException(status_code=500, detail=f"File write error: {exc}") from exc

    invalidate_cache()
    updated = scan_track(file_path)
    if updated is None:
        raise HTTPException(status_code=500, detail="Re-scan failed after metadata update")
    return _strip_art(updated)


@router.post("/refresh")
def refresh_library():
    """Force a rescan of the library directory."""
    tracks = scanner_get_library(LIBRARY_PATH, force_refresh=True)
    return {"track_count": len(tracks)}


@router.post("/retag", status_code=202)
async def start_retag():
    """
    Look up proper metadata (title, artist, album, art) for every track in the
    library and write the tags back to the files.  Sources: Spotify import queue,
    MusicBrainz (ISRC + text search), Cover Art Archive.
    Poll GET /library/retag/status for progress.
    """
    status = get_retag_status()
    if status.status == "running":
        raise HTTPException(status_code=409, detail="Retag already running")
    asyncio.create_task(retag_library())
    return {"status": "started"}


@router.get("/retag/status")
def retag_status():
    """Return current retag job progress."""
    s = get_retag_status()
    return {
        "status": s.status,
        "total": s.total,
        "processed": s.processed,
        "progress_pct": s.progress_pct,
        "current_track": s.current_track,
        "updated": s.updated,
        "failed": s.failed,
    }
