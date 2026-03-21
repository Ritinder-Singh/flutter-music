import os

from fastapi import APIRouter, HTTPException, Query
from fastapi.responses import RedirectResponse

from services.streaming_auth import get_spotify_auth_url, handle_spotify_callback, has_youtube_cookies

router = APIRouter(prefix="/auth", tags=["auth"])

# Redirect destination after successful Spotify OAuth — can be overridden via env var
_WEB_REDIRECT = os.getenv("SPOTIFY_SUCCESS_REDIRECT", "/dashboard")


@router.get("/spotify/authorize")
def spotify_authorize():
    """Return the Spotify OAuth URL. Open this in a browser to begin the auth flow."""
    return {"auth_url": get_spotify_auth_url()}


@router.get("/spotify/callback")
def spotify_callback(code: str = Query(...), state: str = Query(None)):
    """
    Spotify redirects here after the user logs in.
    Exchanges the code for tokens, persists them, then redirects to the web app.
    """
    try:
        handle_spotify_callback(code)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Spotify OAuth failed: {exc}") from exc
    return RedirectResponse(url=f"{_WEB_REDIRECT}?spotify_connected=true")


@router.get("/status")
def auth_status():
    """Return which streaming services have credentials configured."""
    from services.streaming_auth import get_spotify_client
    return {
        "spotify_connected": get_spotify_client() is not None,
        "youtube_cookies_present": has_youtube_cookies(),
    }
