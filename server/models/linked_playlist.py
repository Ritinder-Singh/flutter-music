from datetime import datetime
from typing import Optional

from pydantic import BaseModel


class LinkedPlaylist(BaseModel):
    id: str
    source_url: str
    service: str  # spotify | youtube_music | apple_music
    pixelpod_playlist_id: str
    playlist_name: str
    last_synced_at: Optional[datetime] = None
    schedule: str = "nightly"  # nightly | weekly | manual
    created_at: datetime
