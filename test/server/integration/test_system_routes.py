"""
Integration tests for routes/system.py — GET /system/storage.
"""
import shutil
from unittest.mock import patch


# shutil.disk_usage returns a named tuple with .total/.used/.free
_DISK_USAGE = shutil.disk_usage.__doc__ and None  # just to import shutil above
_DiskUsage = shutil.disk_usage("/")  # get the namedtuple type
_DISK_USAGE = type(_DiskUsage)(total=64_000_000_000, used=12_000_000_000, free=52_000_000_000)


def test_storage_returns_200(app_client):
    with patch("shutil.disk_usage", return_value=_DISK_USAGE), \
         patch("services.ipod.find_ipod", return_value=None):
        resp = app_client.get("/system/storage")
    assert resp.status_code == 200


def test_storage_shape(app_client):
    with patch("shutil.disk_usage", return_value=_DISK_USAGE), \
         patch("services.ipod.find_ipod", return_value=None):
        data = app_client.get("/system/storage").json()

    required_keys = {
        "pi_total_bytes", "pi_used_bytes", "pi_free_bytes",
        "library_size_bytes", "track_count", "by_format",
        "ipod_connected", "ipod_total_bytes", "ipod_free_bytes",
    }
    assert required_keys.issubset(data.keys())


def test_storage_pi_values(app_client):
    with patch("shutil.disk_usage", return_value=_DISK_USAGE), \
         patch("services.ipod.find_ipod", return_value=None):
        data = app_client.get("/system/storage").json()

    assert data["pi_total_bytes"] == 64_000_000_000
    assert data["pi_used_bytes"] == 12_000_000_000
    assert data["pi_free_bytes"] == 52_000_000_000


def test_storage_no_ipod(app_client):
    with patch("shutil.disk_usage", return_value=_DISK_USAGE), \
         patch("services.ipod.find_ipod", return_value=None):
        data = app_client.get("/system/storage").json()

    assert data["ipod_connected"] is False
    assert data["ipod_total_bytes"] is None
    assert data["ipod_free_bytes"] is None


def test_storage_track_count_non_negative(app_client):
    with patch("shutil.disk_usage", return_value=_DISK_USAGE), \
         patch("services.ipod.find_ipod", return_value=None):
        data = app_client.get("/system/storage").json()

    assert isinstance(data["track_count"], int)
    assert data["track_count"] >= 0


def test_storage_by_format_is_dict(app_client):
    with patch("shutil.disk_usage", return_value=_DISK_USAGE), \
         patch("services.ipod.find_ipod", return_value=None):
        data = app_client.get("/system/storage").json()

    assert isinstance(data["by_format"], dict)
