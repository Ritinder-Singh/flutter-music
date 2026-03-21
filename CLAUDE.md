# PixelPod — Claude Context

## Project Purpose

PixelPod is a cross-platform iPod companion app. The core value prop is **bridging classic iPod hardware with modern music management workflows** — replacing outdated iTunes/Finder sync with a self-hosted, network-based alternative.

This is a portfolio/personal project highlighted on resume and GitHub. Code quality and architecture decisions should be defensible and interesting to a recruiter/technical interviewer.

## Monorepo Structure

```
flutter/    — Flutter/Dart app (Android, iOS, macOS, Windows, Linux, Web)
server/     — Python FastAPI backend (runs on Raspberry Pi via Podman)
swift/      — Native SwiftUI iPhone app (iOS 17+)
test/       — pytest server tests (Flutter tests are in flutter/test/)
scripts/    — Deploy script, IMAP watcher, systemd service
```

## Architecture

- **Flutter app (`flutter/`):** Dart — 6 platforms from one codebase; JWT auth; server URL baked in via `--dart-define-from-file=config/<env>.json`
- **Backend (`server/`):** Python FastAPI — self-hosted Raspberry Pi via Podman; JWT login with Argon2; slowapi rate limiting
- **Swift app (`swift/`):** Native SwiftUI — second first-class iOS client
- **CI/CD:** Jenkins on Raspberry Pi, Podman, local registry at `registry.lan:5000`, staging on ports 8010/8011
- **Communication:** HTTP over local network; Bearer JWT token on all requests

## Key Files

| Path | Purpose |
|---|---|
| `flutter/lib/main.dart` | App entry point — SharedPreferences init, AudioService init, ProviderScope |
| `flutter/lib/app.dart` | MaterialApp.router with dark theme |
| `flutter/lib/core/router/router.dart` | go_router — all routes + auth redirect guard |
| `flutter/lib/core/api/api_client.dart` | All HTTP calls — AuthInterceptor adds Bearer token |
| `flutter/lib/core/api/auth_interceptor.dart` | Dio interceptor — injects token, handles 401 logout |
| `flutter/lib/core/providers/api_client_provider.dart` | Injects auth callbacks into ApiClient |
| `flutter/lib/core/providers/settings_provider.dart` | Server URL from `--dart-define=SERVER_URL` |
| `flutter/lib/features/auth/providers/auth_token_provider.dart` | JWT token in SharedPreferences — setToken/logout |
| `flutter/lib/features/auth/screens/login_screen.dart` | Login form — orange/black theme |
| `flutter/pubspec.yaml` | Flutter dependencies |
| `flutter/config/production.json` | Build-time SERVER_URL for production APK/Web |
| `flutter/config/staging.json` | Build-time SERVER_URL for staging APK/Web |
| `flutter/config/development.json` | Build-time SERVER_URL for local dev |
| `flutter/Makefile` | Build shortcuts: `make apk-prod`, `make web-staging`, `make test`, etc. |
| `server/main.py` | FastAPI app, lifespan, router registration, slowapi middleware |
| `server/routes/auth.py` | `/auth/login` (JWT+Argon2+rate limit), `/auth/me`, Spotify OAuth |
| `server/routes/library.py` | Library CRUD + upload/delete/patch + retag endpoints |
| `server/shared_limiter.py` | Shared slowapi Limiter instance (avoids circular imports) |
| `server/services/scanner.py` | Audio file scanner, ISRC extraction, LRU cache |
| `server/services/sync_service.py` | Rockbox-native file sync — `shutil.copy2()` to `Music/PixelPod/` |
| `server/services/retagger.py` | MusicBrainz + Cover Art Archive metadata enrichment |
| `server/services/importer.py` | yt-dlp/spotdl import pipeline with `--embed-metadata --embed-thumbnail` |
| `server/models/track.py` | Track + TrackUpdate Pydantic models |
| `server/docker-compose.yml` | Production — port 8000, `registry.lan:5000/pixelpod-server:latest` |
| `server/docker-compose.staging.yml` | Staging — port 8010 (API) + 8011 (Flutter Web) |
| `server/nginx-staging.conf` | Nginx SPA config for Flutter Web staging |
| `server/.env.example` | Template for all environment variables |
| `Jenkinsfile` | Full CI/CD pipeline — tests, coverage, screenshots, APK, image push, staging, email, prod approval |
| `scripts/deploy-pixelpod.sh` | Podman build/push/deploy (staging|production|all) |
| `scripts/imap_watcher.py` | IMAP poller — `DEPLOY PROD <N>` reply → Jenkins API approval |
| `scripts/pixelpod-imap-watcher.service` | systemd unit for IMAP watcher |
| `swift/PixelPod.xcodeproj` | Xcode project (iOS 17+, free Apple Dev account) |
| `swift/SETUP.md` | Xcode signing + deploy instructions |

## Backend Stack

- FastAPI + uvicorn
- mutagen — audio tag read/write (easy=True)
- aiofiles — async file streaming for uploads
- spotipy — Spotify Web API + OAuth
- yt-dlp — YouTube Music downloads with `--embed-metadata --embed-thumbnail`
- pyacoustid / fpcalc — Chromaprint fingerprinting
- APScheduler — nightly linked-playlist auto-sync
- python-jose — JWT token creation/validation
- argon2-cffi — Argon2 password hashing
- slowapi — rate limiting (login: 5 req/min/IP)
- Podman (target deploy), Jenkins CI/CD, local registry at `registry.lan:5000`

## Flutter Auth Flow

1. App starts → `authTokenProvider.build()` reads token from SharedPreferences
2. `_routerProvider` watches `authTokenProvider` — rebuilds GoRouter on auth state change
3. GoRouter `redirect`: if no token → `/login`; if token + on `/login` → `/`
4. `LoginScreen` calls `apiClient.login()` → `authTokenProvider.setToken()` → router redirects
5. All API calls go through `AuthInterceptor` (adds Bearer header)
6. On 401 → `onUnauthorized()` → `authTokenProvider.logout()` → router redirects to `/login`

## Build System

Server URL is baked into the Flutter binary at build time:
```bash
# Using Makefile shortcuts:
make apk-prod      # → reads flutter/config/production.json
make web-staging   # → reads flutter/config/staging.json
make run-dev       # → reads flutter/config/development.json

# Or manually:
flutter build apk --dart-define-from-file=config/production.json
```

Edit `flutter/config/<env>.json` before building with the actual server IP.

## Resume / Positioning

> "Built a cross-platform iPod companion app in Flutter targeting 6 platforms from a single codebase, bridging classic iPod hardware with modern music management workflows. Developed a Python FastAPI backend on a self-hosted Raspberry Pi cluster using Podman for local audio library management and sync, with a full Jenkins CI/CD pipeline including automated testing, coverage reporting, and email-triggered production deployments."

Keep this framing in mind when making architectural decisions.
