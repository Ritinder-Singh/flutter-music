"""
Integration tests for routes/auth.py — Spotify auth status and OAuth URL.
"""
from unittest.mock import patch

import pytest


# ── GET /auth/status ──────────────────────────────────────────────────────────

def test_auth_status_returns_200(app_client):
    """Status endpoint always returns 200 with expected keys."""
    with patch("services.streaming_auth.get_spotify_client", return_value=None), \
         patch("routes.auth.has_youtube_cookies", return_value=False):
        resp = app_client.get("/auth/status")
    assert resp.status_code == 200
    data = resp.json()
    assert "spotify_connected" in data
    assert "youtube_cookies_present" in data


def test_auth_status_spotify_not_connected(app_client):
    with patch("services.streaming_auth.get_spotify_client", return_value=None), \
         patch("routes.auth.has_youtube_cookies", return_value=False):
        resp = app_client.get("/auth/status")
    data = resp.json()
    assert data["spotify_connected"] is False
    assert data["youtube_cookies_present"] is False


def test_auth_status_youtube_cookies_present(app_client):
    with patch("services.streaming_auth.get_spotify_client", return_value=None), \
         patch("routes.auth.has_youtube_cookies", return_value=True):
        resp = app_client.get("/auth/status")
    assert resp.json()["youtube_cookies_present"] is True


# ── GET /auth/spotify/authorize ───────────────────────────────────────────────

def test_spotify_authorize_returns_auth_url(app_client):
    fake_url = "https://accounts.spotify.com/authorize?client_id=test&response_type=code"
    with patch("routes.auth.get_spotify_auth_url", return_value=fake_url):
        resp = app_client.get("/auth/spotify/authorize")
    assert resp.status_code == 200
    assert resp.json()["auth_url"] == fake_url


# ── GET /auth/spotify/callback ────────────────────────────────────────────────

def test_spotify_callback_success_redirects(app_client):
    with patch("routes.auth.handle_spotify_callback", return_value=None):
        resp = app_client.get(
            "/auth/spotify/callback?code=authcode123",
            follow_redirects=False,
        )
    assert resp.status_code in (302, 307)
    assert "spotify_connected=true" in resp.headers["location"]


def test_spotify_callback_failure_returns_500(app_client):
    with patch("services.streaming_auth.handle_spotify_callback",
               side_effect=RuntimeError("bad token")):
        resp = app_client.get("/auth/spotify/callback?code=bad")
    assert resp.status_code == 500
    assert "Spotify OAuth failed" in resp.json()["detail"]
