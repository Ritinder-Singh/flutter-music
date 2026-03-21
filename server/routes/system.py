import os
import shutil

from fastapi import APIRouter

from services.ipod import find_ipod, iPodDevice
from services.scanner import get_library

router = APIRouter(prefix="/system", tags=["system"])

LIBRARY_PATH = os.getenv("LIBRARY_PATH", os.path.expanduser("~/Music"))


@router.get("/storage")
def get_storage():
    """
    Return Pi disk usage, library statistics, and iPod capacity (if connected).
    """
    # Pi disk stats
    pi_usage = shutil.disk_usage(LIBRARY_PATH)

    # Library stats
    tracks = get_library(LIBRARY_PATH)
    by_format: dict[str, int] = {}
    library_size = 0
    for t in tracks:
        fmt = t.get("format", "unknown")
        by_format[fmt] = by_format.get(fmt, 0) + 1
        try:
            library_size += os.path.getsize(t["file_path"])
        except OSError:
            pass

    # iPod stats
    ipod_mount = find_ipod()
    ipod_connected = ipod_mount is not None
    ipod_total: int | None = None
    ipod_free: int | None = None
    if ipod_mount:
        try:
            with iPodDevice(ipod_mount) as ipod:
                ipod_total = ipod.total_bytes
                ipod_free = ipod.free_bytes
        except Exception:
            pass

    return {
        "pi_total_bytes": pi_usage.total,
        "pi_used_bytes": pi_usage.used,
        "pi_free_bytes": pi_usage.free,
        "library_size_bytes": library_size,
        "track_count": len(tracks),
        "by_format": by_format,
        "ipod_connected": ipod_connected,
        "ipod_total_bytes": ipod_total,
        "ipod_free_bytes": ipod_free,
    }
