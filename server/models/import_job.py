from datetime import datetime
from enum import Enum
from typing import Optional
import uuid

from pydantic import BaseModel


class DownloadItemStatus(str, Enum):
    PENDING = "pending"
    DOWNLOADING = "downloading"
    VERIFYING = "verifying"
    CONFIRMED = "confirmed"
    NEEDS_REVIEW = "needs_review"
    FAILED = "failed"
    CANCELLED = "cancelled"
    SKIPPED = "skipped"


class QueueStatus(str, Enum):
    PENDING = "pending"
    RUNNING = "running"
    COMPLETED = "completed"
    FAILED = "failed"
    CANCELLED = "cancelled"


class DownloadItem(BaseModel):
    id: str
    job_id: str
    title: str
    artist: str
    isrc: Optional[str] = None
    source_url: Optional[str] = None
    service: str  # spotify | youtube_music | apple_music
    status: DownloadItemStatus = DownloadItemStatus.PENDING
    error: Optional[str] = None
    confidence_score: Optional[float] = None
    track_id: Optional[str] = None  # set once the track is added to the library
    created_at: datetime
    updated_at: datetime


class ImportJob(BaseModel):
    id: str
    source_url: str
    service: str  # spotify | youtube_music | apple_music
    playlist_name: str
    playlist_id: Optional[str] = None  # PixelPod playlist ID, set after creation
    status: QueueStatus = QueueStatus.PENDING
    total_tracks: int = 0
    items: list[DownloadItem] = []
    created_at: datetime
    updated_at: datetime

    @property
    def pending_count(self) -> int:
        return sum(1 for i in self.items if i.status == DownloadItemStatus.PENDING)

    @property
    def downloading_count(self) -> int:
        return sum(1 for i in self.items if i.status == DownloadItemStatus.DOWNLOADING)

    @property
    def confirmed_count(self) -> int:
        return sum(1 for i in self.items if i.status == DownloadItemStatus.CONFIRMED)

    @property
    def needs_review_count(self) -> int:
        return sum(1 for i in self.items if i.status == DownloadItemStatus.NEEDS_REVIEW)

    @property
    def failed_count(self) -> int:
        return sum(1 for i in self.items if i.status == DownloadItemStatus.FAILED)
