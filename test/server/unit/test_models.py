"""Unit tests for Pydantic models."""
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[3] / "prod" / "bin" / "server"))

from models.track import Album, Artist, Track


class TestTrackModel:
    def test_valid_track(self):
        t = Track(
            id="abc",
            title="Song",
            artist="Band",
            album="Record",
            duration=180.5,
            file_path="/music/song.mp3",
            format="mp3",
        )
        assert t.id == "abc"
        assert t.duration == 180.5
        assert t.track_number is None
        assert t.year is None

    def test_track_with_optional_fields(self):
        t = Track(
            id="x",
            title="T",
            artist="A",
            album="B",
            duration=60.0,
            file_path="/f.flac",
            format="flac",
            track_number=3,
            year=2022,
        )
        assert t.track_number == 3
        assert t.year == 2022

    def test_track_missing_required_field(self):
        with pytest.raises(Exception):  # ValidationError
            Track(title="No ID")  # type: ignore[call-arg]


class TestAlbumModel:
    def test_valid_album(self):
        a = Album(name="Greatest Hits", artist="Band", track_count=12)
        assert a.name == "Greatest Hits"
        assert a.year is None

    def test_album_with_year(self):
        a = Album(name="Album", artist="A", track_count=5, year=1999)
        assert a.year == 1999


class TestArtistModel:
    def test_valid_artist(self):
        a = Artist(name="The Band", album_count=3, track_count=30)
        assert a.name == "The Band"
        assert a.album_count == 3
        assert a.track_count == 30
