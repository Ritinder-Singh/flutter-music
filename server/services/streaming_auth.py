"""
Spotify OAuth token management and YouTube Premium cookie loading.

Spotify flow (browser-based, works on headless Pi):
  1. Client calls GET /auth/spotify/authorize → gets auth URL
  2. User opens URL in browser, logs in, Spotify redirects to /auth/spotify/callback
  3. Pi exchanges code for tokens, stores refresh token in data/spotify_tokens.json

YouTube Premium:
  Export cookies from Chrome/Firefox while logged into YouTube Music Premium.
  Save to the path pointed to by YTDLP_COOKIES_PATH env var.
"""

import os
from pathlib import Path
from typing import Optional

import spotipy
from spotipy.oauth2 import SpotifyOAuth

DATA_PATH = os.getenv("DATA_PATH", os.path.expanduser("~/.pixelpod"))
SPOTIFY_TOKENS_PATH = Path(DATA_PATH) / "spotify_tokens.json"

SPOTIFY_CLIENT_ID = os.getenv("SPOTIFY_CLIENT_ID", "")
SPOTIFY_CLIENT_SECRET = os.getenv("SPOTIFY_CLIENT_SECRET", "")
SPOTIFY_REDIRECT_URI = os.getenv(
    "SPOTIFY_REDIRECT_URI", "http://localhost:8000/auth/spotify/callback"
)
SPOTIFY_SCOPES = (
    "user-library-read "
    "playlist-read-private "
    "playlist-read-collaborative"
)

YTDLP_COOKIES_PATH = os.getenv(
    "YTDLP_COOKIES_PATH", str(Path(DATA_PATH) / "youtube_cookies.txt")
)


def _make_oauth() -> SpotifyOAuth:
    Path(DATA_PATH).mkdir(parents=True, exist_ok=True)
    return SpotifyOAuth(
        client_id=SPOTIFY_CLIENT_ID,
        client_secret=SPOTIFY_CLIENT_SECRET,
        redirect_uri=SPOTIFY_REDIRECT_URI,
        scope=SPOTIFY_SCOPES,
        cache_path=str(SPOTIFY_TOKENS_PATH),
        open_browser=False,
    )


def get_spotify_auth_url() -> str:
    """Return the Spotify authorization URL for the browser OAuth flow."""
    return _make_oauth().get_authorize_url()


def handle_spotify_callback(code: str) -> None:
    """Exchange an authorization code for tokens and persist them to disk."""
    oauth = _make_oauth()
    oauth.get_access_token(code, as_dict=True, check_cache=False)


def get_spotify_client() -> Optional[spotipy.Spotify]:
    """
    Return an authenticated Spotify client using the cached refresh token,
    or None if the user has not completed OAuth.
    """
    if not SPOTIFY_TOKENS_PATH.exists():
        return None
    oauth = _make_oauth()
    token_info = oauth.get_cached_token()
    if not token_info:
        return None
    if oauth.is_token_expired(token_info):
        token_info = oauth.refresh_access_token(token_info["refresh_token"])
    return spotipy.Spotify(auth=token_info["access_token"])


def has_youtube_cookies() -> bool:
    return os.path.isfile(YTDLP_COOKIES_PATH)


def get_ytdlp_cookie_args() -> list[str]:
    """Return yt-dlp CLI args for cookie auth, or empty list if no cookies file."""
    return ["--cookies", YTDLP_COOKIES_PATH] if has_youtube_cookies() else []
