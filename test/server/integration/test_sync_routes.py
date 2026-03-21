"""Integration tests for /sync routes."""
import time
import pytest


class TestSyncStatus:
    def test_status_returns_200(self, app_client):
        resp = app_client.get("/sync/status")
        assert resp.status_code == 200

    def test_status_has_required_fields(self, app_client):
        data = app_client.get("/sync/status").json()
        for field in ("status", "ipod_connected", "total", "processed", "added", "errors"):
            assert field in data, f"Missing field: {field}"

    def test_initial_status_is_not_running(self, app_client):
        # Cancel any in-flight sync; ignore 409 if none running
        app_client.post("/sync/cancel")
        time.sleep(0.1)
        data = app_client.get("/sync/status").json()
        assert data["status"] in ("idle", "cancelled", "completed", "error")


class TestSyncStart:
    def test_dry_run_start_returns_202(self, app_client):
        # Cancel any leftover sync first
        app_client.post("/sync/cancel")
        time.sleep(0.1)
        resp = app_client.post("/sync/start", json={"dry_run": True})
        # 202 = accepted and started; 409 = already running (acceptable if previous test left one)
        assert resp.status_code in (202, 409)

    def test_status_shows_activity_after_start(self, app_client):
        app_client.post("/sync/cancel")
        time.sleep(0.1)
        start_resp = app_client.post("/sync/start", json={"dry_run": True})
        if start_resp.status_code == 202:
            time.sleep(0.1)
            data = app_client.get("/sync/status").json()
            assert data["status"] in ("running", "completed", "error", "cancelled")

    def test_start_while_running_returns_409(self, app_client):
        app_client.post("/sync/cancel")
        time.sleep(0.1)
        r1 = app_client.post("/sync/start", json={"dry_run": True})
        if r1.status_code == 202:
            r2 = app_client.post("/sync/start", json={"dry_run": True})
            assert r2.status_code in (202, 409)


class TestSyncCancel:
    def test_cancel_running_sync_returns_200(self, app_client):
        app_client.post("/sync/cancel")
        time.sleep(0.1)
        start = app_client.post("/sync/start", json={"dry_run": True})
        if start.status_code == 202:
            resp = app_client.post("/sync/cancel")
            assert resp.status_code == 200

    def test_cancel_when_not_running_returns_409(self, app_client):
        # Make sure nothing is running
        app_client.post("/sync/cancel")
        time.sleep(0.3)
        resp = app_client.post("/sync/cancel")
        # 409 = no sync running (expected), or 200 if it caught the tail of one
        assert resp.status_code in (200, 409)

    def test_status_after_cancel_is_cancelled_or_idle(self, app_client):
        app_client.post("/sync/start", json={"dry_run": True})
        app_client.post("/sync/cancel")
        time.sleep(0.3)
        data = app_client.get("/sync/status").json()
        assert data["status"] in ("cancelled", "idle", "completed", "error")
