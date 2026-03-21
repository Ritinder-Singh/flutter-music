"""
Shared pytest fixtures for PixelPod server tests.

Usage: run from repo root with:
    cd test/server && pytest -v
  or:
    pytest test/server/ -v
"""
import io
import os
import sys
import struct
import pytest
from pathlib import Path

# Allow imports from the server package without installation
SERVER_ROOT = Path(__file__).parents[2] / "server"
sys.path.insert(0, str(SERVER_ROOT))


def _make_minimal_mp3(
    path: Path,
    title: str = "Test Song",
    artist: str = "Test Artist",
    album: str = "Test Album",
) -> None:
    """Write a minimal but valid MP3 file (ID3v2.3 tags + one MPEG frame) for mutagen."""

    def _id3_frame(fid: bytes, value: str) -> bytes:
        enc_value = value.encode("latin-1")
        # size field includes the encoding byte; matches mutagen lenient parsing
        size = 1 + len(enc_value)
        return fid + struct.pack(">I", size) + b"\x00\x00" + b"\x00" + enc_value

    # ID3v2.3 header — syncsafe size = 512
    id3_header = b"ID3\x03\x00\x00" + b"\x00\x00\x04\x00"
    payload = _id3_frame(b"TIT2", title) + _id3_frame(b"TPE1", artist) + _id3_frame(b"TALB", album)
    padding = b"\x00" * max(0, 512 - len(payload))

    # 4× MPEG1 Layer3 frames: 128kbps, 44100Hz, mono, no CRC
    # Frame size = floor(144 * 128000 / 44100) = 417 bytes per frame
    # mutagen needs min_frames=2 to accept the file; 4 frames = non-sketchy result
    mpeg_header = b"\xff\xfb\x90\xc0"
    mpeg_frame = mpeg_header + b"\x00" * (417 - 4)

    path.write_bytes(id3_header + payload + padding + mpeg_frame * 4)


@pytest.fixture()
def make_mp3_file():
    """Return the _make_minimal_mp3 helper so tests can create more MP3 files."""
    return _make_minimal_mp3


@pytest.fixture()
def music_path(tmp_path) -> Path:
    """Per-test temp directory with two minimal MP3 files for scanner unit tests."""
    _make_minimal_mp3(tmp_path / "track1.mp3", "Hello", "World", "EP")
    _make_minimal_mp3(tmp_path / "track2.mp3", "Foo", "Bar", "LP")
    return tmp_path


@pytest.fixture(scope="session")
def music_dir(tmp_path_factory) -> Path:
    """Create a temp directory with one minimal MP3 and one FLAC stub."""
    d = tmp_path_factory.mktemp("music")
    _make_minimal_mp3(d / "test_song.mp3")
    # Stub FLAC (mutagen handles gracefully even if minimal)
    (d / "stub.flac").write_bytes(b"fLaC" + b"\x00" * 100)
    return d


@pytest.fixture(scope="session")
def app_client(music_dir):
    """FastAPI TestClient with LIBRARY_PATH pointed at the temp music dir."""
    os.environ["LIBRARY_PATH"] = str(music_dir)
    os.environ["DATA_PATH"] = str(music_dir / "data")
    (music_dir / "data").mkdir(exist_ok=True)

    # Import here so env vars are set first
    from fastapi.testclient import TestClient
    from main import app  # noqa: PLC0415

    # Clear library cache between test sessions
    from services.scanner import invalidate_cache
    invalidate_cache()

    with TestClient(app) as client:
        yield client
