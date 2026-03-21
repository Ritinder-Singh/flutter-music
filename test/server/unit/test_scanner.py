"""Unit tests for the library scanner service."""
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[3] / "prod" / "bin" / "server"))

# music_path fixture is provided by test/server/conftest.py
# It creates a tmp dir with two minimal MP3 files: track1.mp3 and track2.mp3


class TestScanTrack:
    def test_scan_track_returns_dict_with_required_keys(self, music_path):
        from services.scanner import scan_track
        result = scan_track(str(music_path / "track1.mp3"))
        assert result is not None, "scan_track returned None — mutagen failed to parse the file"
        for key in ("id", "title", "artist", "album", "duration", "file_path", "format"):
            assert key in result

    def test_scan_track_format_is_mp3(self, music_path):
        from services.scanner import scan_track
        result = scan_track(str(music_path / "track1.mp3"))
        assert result is not None
        assert result["format"] == "mp3"

    def test_scan_track_nonexistent_returns_none(self, tmp_path):
        from services.scanner import scan_track
        result = scan_track(str(tmp_path / "ghost.mp3"))
        assert result is None

    def test_scan_track_id_is_stable(self, music_path):
        from services.scanner import scan_track
        r1 = scan_track(str(music_path / "track1.mp3"))
        r2 = scan_track(str(music_path / "track1.mp3"))
        assert r1 is not None and r2 is not None
        assert r1["id"] == r2["id"]

    def test_scan_unsupported_extension_returns_none(self, tmp_path):
        from services.scanner import scan_track
        unsupported = tmp_path / "doc.txt"
        unsupported.write_text("not audio")
        assert scan_track(str(unsupported)) is None


class TestGetLibrary:
    def test_returns_list_of_tracks(self, music_path):
        from services.scanner import get_library, invalidate_cache
        invalidate_cache()
        tracks = get_library(str(music_path))
        assert len(tracks) == 2
        assert all(isinstance(t, dict) for t in tracks)

    def test_cache_returns_same_list_object(self, music_path):
        from services.scanner import get_library, invalidate_cache
        invalidate_cache()
        first = get_library(str(music_path))
        second = get_library(str(music_path))
        assert first is second

    def test_force_refresh_rescans(self, music_path, make_mp3_file):
        from services import scanner
        scanner.invalidate_cache()
        first = scanner.get_library(str(music_path))
        # Add a new file to the same directory
        make_mp3_file(music_path / "extra.mp3", title="Extra", artist="A", album="B")
        refreshed = scanner.get_library(str(music_path), force_refresh=True)
        assert len(refreshed) > len(first)

    def test_invalidate_cache_clears(self, music_path):
        from services import scanner
        scanner.get_library(str(music_path))
        scanner.invalidate_cache()
        assert scanner._library_cache == []
