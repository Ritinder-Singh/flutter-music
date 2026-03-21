from pydantic import BaseModel
from typing import List, Optional
from datetime import datetime


class Playlist(BaseModel):
    id: str
    name: str
    track_ids: List[str]
    created_at: datetime
    updated_at: datetime


class PlaylistCreate(BaseModel):
    name: str
    track_ids: List[str] = []


class PlaylistUpdate(BaseModel):
    name: Optional[str] = None
    track_ids: Optional[List[str]] = None
