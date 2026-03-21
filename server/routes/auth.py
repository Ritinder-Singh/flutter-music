import os
from datetime import datetime, timedelta, timezone

from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError
from fastapi import APIRouter, Depends, HTTPException, Query, Request
from fastapi.responses import RedirectResponse
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jose import JWTError, jwt
from pydantic import BaseModel

from services.streaming_auth import get_spotify_auth_url, handle_spotify_callback, has_youtube_cookies
from shared_limiter import limiter

router = APIRouter(prefix="/auth", tags=["auth"])

# ── JWT config ────────────────────────────────────────────────────────────────

_JWT_SECRET = os.getenv("JWT_SECRET", "change-me-in-production-generate-with-secrets.token_hex(32)")
_ALGORITHM = "HS256"
_EXPIRE_HOURS = 24

_ph = PasswordHasher()
_bearer = HTTPBearer(auto_error=False)


class _LoginRequest(BaseModel):
    username: str
    password: str


def _create_token(username: str) -> str:
    exp = datetime.now(timezone.utc) + timedelta(hours=_EXPIRE_HOURS)
    return jwt.encode({"sub": username, "exp": exp}, _JWT_SECRET, algorithm=_ALGORITHM)


def _decode_token(token: str) -> str:
    try:
        payload = jwt.decode(token, _JWT_SECRET, algorithms=[_ALGORITHM])
        return payload["sub"]
    except JWTError:
        raise HTTPException(status_code=401, detail="Invalid or expired token")


def require_auth(credentials: HTTPAuthorizationCredentials = Depends(_bearer)) -> str:
    """Dependency: validates Bearer token, returns username. Raises 401 on failure."""
    if credentials is None:
        raise HTTPException(status_code=401, detail="Not authenticated")
    return _decode_token(credentials.credentials)


@router.post("/login")
@limiter.limit("5/minute")
async def login(request: Request, body: _LoginRequest):
    """
    Authenticate with username + password.
    Password must be stored as an Argon2 hash in ADMIN_PASSWORD_HASH env var.
    Generate with: python -c "from argon2 import PasswordHasher; print(PasswordHasher().hash('yourpass'))"
    """
    expected_user = os.getenv("ADMIN_USERNAME", "admin")
    password_hash = os.getenv("ADMIN_PASSWORD_HASH", "")

    if not password_hash:
        raise HTTPException(status_code=503, detail="Auth not configured — set ADMIN_PASSWORD_HASH env var")

    if body.username != expected_user:
        raise HTTPException(status_code=401, detail="Invalid credentials")

    try:
        _ph.verify(password_hash, body.password)
    except VerifyMismatchError:
        raise HTTPException(status_code=401, detail="Invalid credentials")

    token = _create_token(body.username)
    return {"access_token": token, "token_type": "bearer"}


@router.get("/me")
def me(username: str = Depends(require_auth)):
    """Verify token validity and return the authenticated username."""
    return {"username": username}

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
