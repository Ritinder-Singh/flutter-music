from pydantic import BaseModel
from typing import Optional


class Track(BaseModel):
    id: str
    title: str
    artist: str
    album: str
    duration: float  # seconds
    file_path: str
    format: str  # mp3, flac, m4a, ogg, etc.
    track_number: Optional[int] = None
    year: Optional[int] = None
    isrc: Optional[str] = None


class Album(BaseModel):
    name: str
    artist: str
    track_count: int
    year: Optional[int] = None


class Artist(BaseModel):
    name: str
    album_count: int
    track_count: int


class TrackUpdate(BaseModel):
    title: Optional[str] = None
    artist: Optional[str] = None
    album: Optional[str] = None
    year: Optional[int] = None
    isrc: Optional[str] = None
