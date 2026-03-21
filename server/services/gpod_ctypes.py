"""
Drop-in ctypes replacement for the `gpod` Python module.

Uses gpod_shim.so — a thin C wrapper compiled at Docker build time against
libgpod-dev — to avoid the need for the unmaintained python3-gpod apt package,
which was dropped from all modern Debian/Ubuntu releases.

Implements the subset of the gpod API used by ipod.py:
  gpod.Database(mountpoint), gpod.Track(path), gpod.Playlist(name)
"""

import ctypes
from pathlib import Path

# ── Load shared library ────────────────────────────────────────────────────────

_SHIM = Path(__file__).parent / "gpod_shim.so"
_lib = ctypes.CDLL(str(_SHIM))  # raises OSError if shim not compiled

# ── Function signatures ────────────────────────────────────────────────────────

_lib.gpod_db_open.restype          = ctypes.c_void_p
_lib.gpod_db_open.argtypes         = [ctypes.c_char_p]

_lib.gpod_db_close.restype         = None
_lib.gpod_db_close.argtypes        = [ctypes.c_void_p]

_lib.gpod_db_write.restype         = ctypes.c_int
_lib.gpod_db_write.argtypes        = [ctypes.c_void_p]

_lib.gpod_db_track_count.restype   = ctypes.c_int
_lib.gpod_db_track_count.argtypes  = [ctypes.c_void_p]

_lib.gpod_db_get_track.restype     = ctypes.c_void_p
_lib.gpod_db_get_track.argtypes    = [ctypes.c_void_p, ctypes.c_int]

_lib.gpod_db_add_track.restype     = None
_lib.gpod_db_add_track.argtypes    = [ctypes.c_void_p, ctypes.c_void_p]

_lib.gpod_db_copy_track.restype    = ctypes.c_int
_lib.gpod_db_copy_track.argtypes   = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_char_p]

_lib.gpod_db_remove_track.restype  = None
_lib.gpod_db_remove_track.argtypes = [ctypes.c_void_p, ctypes.c_void_p]

_lib.gpod_db_playlist_count.restype   = ctypes.c_int
_lib.gpod_db_playlist_count.argtypes  = [ctypes.c_void_p]

_lib.gpod_db_get_playlist.restype     = ctypes.c_void_p
_lib.gpod_db_get_playlist.argtypes    = [ctypes.c_void_p, ctypes.c_int]

_lib.gpod_db_add_playlist.restype     = None
_lib.gpod_db_add_playlist.argtypes    = [ctypes.c_void_p, ctypes.c_void_p]

_lib.gpod_db_remove_playlist.restype  = None
_lib.gpod_db_remove_playlist.argtypes = [ctypes.c_void_p, ctypes.c_void_p]

_lib.gpod_track_new.restype           = ctypes.c_void_p
_lib.gpod_track_new.argtypes          = []

_lib.gpod_track_free.restype          = None
_lib.gpod_track_free.argtypes         = [ctypes.c_void_p]

_lib.gpod_track_get_title.restype     = ctypes.c_char_p
_lib.gpod_track_get_title.argtypes    = [ctypes.c_void_p]

_lib.gpod_track_get_artist.restype    = ctypes.c_char_p
_lib.gpod_track_get_artist.argtypes   = [ctypes.c_void_p]

_lib.gpod_track_get_album.restype     = ctypes.c_char_p
_lib.gpod_track_get_album.argtypes    = [ctypes.c_void_p]

_lib.gpod_track_get_ipod_path.restype  = ctypes.c_char_p
_lib.gpod_track_get_ipod_path.argtypes = [ctypes.c_void_p]

_lib.gpod_track_set_title.restype     = None
_lib.gpod_track_set_title.argtypes    = [ctypes.c_void_p, ctypes.c_char_p]

_lib.gpod_track_set_artist.restype    = None
_lib.gpod_track_set_artist.argtypes   = [ctypes.c_void_p, ctypes.c_char_p]

_lib.gpod_track_set_album.restype     = None
_lib.gpod_track_set_album.argtypes    = [ctypes.c_void_p, ctypes.c_char_p]

_lib.gpod_track_get_track_nr.restype  = ctypes.c_int
_lib.gpod_track_get_track_nr.argtypes = [ctypes.c_void_p]

_lib.gpod_track_set_track_nr.restype  = None
_lib.gpod_track_set_track_nr.argtypes = [ctypes.c_void_p, ctypes.c_int]

_lib.gpod_playlist_new.restype             = ctypes.c_void_p
_lib.gpod_playlist_new.argtypes            = [ctypes.c_char_p]

_lib.gpod_playlist_get_name.restype        = ctypes.c_char_p
_lib.gpod_playlist_get_name.argtypes       = [ctypes.c_void_p]

_lib.gpod_playlist_track_count.restype     = ctypes.c_int
_lib.gpod_playlist_track_count.argtypes    = [ctypes.c_void_p]

_lib.gpod_playlist_is_master.restype       = ctypes.c_int
_lib.gpod_playlist_is_master.argtypes      = [ctypes.c_void_p]

_lib.gpod_playlist_add_track.restype       = None
_lib.gpod_playlist_add_track.argtypes      = [ctypes.c_void_p, ctypes.c_void_p]

_lib.gpod_playlist_get_track.restype       = ctypes.c_void_p
_lib.gpod_playlist_get_track.argtypes      = [ctypes.c_void_p, ctypes.c_int]

# ── Helpers ────────────────────────────────────────────────────────────────────

def _enc(s):
    if s is None:
        return None
    return s.encode() if isinstance(s, str) else s

def _dec(b):
    if b is None:
        return None
    return b.decode(errors="replace") if isinstance(b, bytes) else b

# ── Track proxy ────────────────────────────────────────────────────────────────

_STR_FIELDS = {
    "title":     (_lib.gpod_track_get_title,     _lib.gpod_track_set_title),
    "artist":    (_lib.gpod_track_get_artist,    _lib.gpod_track_set_artist),
    "album":     (_lib.gpod_track_get_album,     _lib.gpod_track_set_album),
    "ipod_path": (_lib.gpod_track_get_ipod_path, None),  # read-only from Python
}
_INT_FIELDS = {
    "track_nr": (_lib.gpod_track_get_track_nr, _lib.gpod_track_set_track_nr),
}


class _Track:
    """Wraps an Itdb_Track* with dict-like access over the fields used by ipod.py."""

    __slots__ = ("_ptr", "_src_path")

    def __init__(self, ptr, src_path=None):
        self._ptr = ptr
        self._src_path = src_path

    def get(self, key, default=None):
        if key in _STR_FIELDS:
            raw = _STR_FIELDS[key][0](self._ptr)
            return _dec(raw) if raw is not None else default
        if key in _INT_FIELDS:
            return _INT_FIELDS[key][0](self._ptr)
        return default

    def __getitem__(self, key):
        val = self.get(key)
        if val is None:
            raise KeyError(key)
        return val

    def __setitem__(self, key, value):
        if key in _STR_FIELDS:
            setter = _STR_FIELDS[key][1]
            if setter is None:
                raise KeyError(f"{key!r} is read-only")
            setter(self._ptr, _enc(str(value) if value is not None else None))
        elif key in _INT_FIELDS:
            _INT_FIELDS[key][1](self._ptr, int(value))
        else:
            raise KeyError(key)


# ── Playlist proxy ─────────────────────────────────────────────────────────────

class _Playlist:
    """Wraps an Itdb_Playlist* with the interface used by ipod.py."""

    __slots__ = ("_ptr",)

    def __init__(self, ptr):
        self._ptr = ptr

    @property
    def name(self):
        return _dec(_lib.gpod_playlist_get_name(self._ptr))

    @property
    def master(self):
        return bool(_lib.gpod_playlist_is_master(self._ptr))

    def __len__(self):
        return _lib.gpod_playlist_track_count(self._ptr)

    def add(self, track: _Track):
        _lib.gpod_playlist_add_track(self._ptr, track._ptr)

    def __iter__(self):
        count = _lib.gpod_playlist_track_count(self._ptr)
        for i in range(count):
            ptr = _lib.gpod_playlist_get_track(self._ptr, i)
            if ptr:
                yield _Track(ptr)


# ── Database ───────────────────────────────────────────────────────────────────

class Database:
    """
    Wraps Itdb_iTunesDB* — drop-in for gpod.Database(mountpoint).
    Typically used as a context manager; writes and closes on __exit__.
    """

    def __init__(self, mountpoint: str):
        self._ptr = _lib.gpod_db_open(_enc(mountpoint))
        if not self._ptr:
            raise RuntimeError(f"Failed to open iPod database at {mountpoint!r}")
        self._pending: list[tuple[_Track, str]] = []

    def close(self):
        if self._ptr:
            _lib.gpod_db_close(self._ptr)
            self._ptr = None

    def copy_delayed_files(self):
        """Copy pending track files to the iPod, then flush the database."""
        failed = []
        for track, src_path in self._pending:
            ok = _lib.gpod_db_copy_track(self._ptr, track._ptr, _enc(src_path))
            if not ok:
                failed.append(track)
        # Remove tracks whose file copy failed — a track with no ipod_path
        # written to the DB corrupts it and prevents future itdb_parse calls.
        for track in failed:
            _lib.gpod_db_remove_track(self._ptr, track._ptr)
        self._pending.clear()
        _lib.gpod_db_write(self._ptr)

    def __iter__(self):
        count = _lib.gpod_db_track_count(self._ptr)
        for i in range(count):
            ptr = _lib.gpod_db_get_track(self._ptr, i)
            if ptr:
                yield _Track(ptr)

    @property
    def Playlists(self) -> list[_Playlist]:
        count = _lib.gpod_db_playlist_count(self._ptr)
        result = []
        for i in range(count):
            ptr = _lib.gpod_db_get_playlist(self._ptr, i)
            if ptr:
                result.append(_Playlist(ptr))
        return result

    def add(self, item):
        if isinstance(item, _Track):
            _lib.gpod_db_add_track(self._ptr, item._ptr)
            if item._src_path:
                self._pending.append((item, item._src_path))
        elif isinstance(item, _Playlist):
            _lib.gpod_db_add_playlist(self._ptr, item._ptr)
        else:
            raise TypeError(f"Cannot add {type(item).__name__!r} to Database")

    def remove(self, item):
        if isinstance(item, _Track):
            _lib.gpod_db_remove_track(self._ptr, item._ptr)
        elif isinstance(item, _Playlist):
            _lib.gpod_db_remove_playlist(self._ptr, item._ptr)
        else:
            raise TypeError(f"Cannot remove {type(item).__name__!r} from Database")


# ── Public constructors ────────────────────────────────────────────────────────

def Track(src_path: str) -> _Track:
    """Create a new track — drop-in for gpod.Track(path)."""
    ptr = _lib.gpod_track_new()
    if not ptr:
        raise RuntimeError("itdb_track_new() returned NULL")
    return _Track(ptr, src_path=src_path)


def Playlist(name: str) -> _Playlist:
    """Create a new playlist — drop-in for gpod.Playlist(name)."""
    ptr = _lib.gpod_playlist_new(_enc(name))
    if not ptr:
        raise RuntimeError(f"itdb_playlist_new({name!r}) returned NULL")
    return _Playlist(ptr)
