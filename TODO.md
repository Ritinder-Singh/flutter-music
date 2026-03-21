# PixelPod — TODO & Implementation Roadmap

> Last updated: 2026-03-17
> See FEATURE_MAP.md for the full audit and architecture decisions.

---

## Status Overview

| Phase | Description | Status |
|---|---|---|
| P0 | Fix blockers | ✅ Done |
| P1 | Backend core | ✅ Done |
| P2 | Flutter skeleton + API | ✅ Done |
| P3 | Audio playback | ✅ Done |
| P4 | iPod sync | ✅ Done |
| P5 | Polish | ✅ Done |

---

## P0 — Unblock Everything ✅

- [x] Renamed app `app` → `pixelpod` in `pubspec.yaml`
- [x] Removed `shelf`, `shelf_router`, `shelf_static` (wrong layer — Dart server in a Flutter client app)
- [x] Fixed `freezed` dep placement; added `freezed_annotation` + `build_runner`; pinned to `^2.5.0` (Dart 3.7.2 compat)
- [x] Added `requirements.txt` to `bin/server/`
- [x] Fixed broken `/dashboard` route (no handler body)
- [x] Migrated Flask → FastAPI (`server.py` → `main.py`)

---

## P1 — Backend Core ✅

- [x] Pydantic models: `Track`, `Album`, `Artist`, `Playlist`, `PlaylistCreate`, `PlaylistUpdate`
- [x] Library scanner (`services/scanner.py`) — mutagen easy-mode tags, module-level cache shared with sync service
- [x] `GET /library` — sorted, paginated
- [x] `GET /library/search?q=` — case-insensitive across title/artist/album
- [x] `GET /library/albums` and `GET /library/artists` — grouped views
- [x] `GET /library/track/{id}/stream` — FileResponse audio streaming
- [x] `GET /library/track/{id}/art` — embedded album art as image/jpeg
- [x] `POST /library/refresh` — force rescan
- [x] Playlist CRUD — `GET/POST/PUT/DELETE /playlists`; persisted to `data/playlists.json`
- [x] `uv` virtual environment — `pyproject.toml`, `.venv`, lockfile
- [x] `Dockerfile` (uv-based, layer-cached) + `docker-compose.yml` (volume mounts for music dir + data)

---

## P2 — Flutter Skeleton + API Connection ✅

- [x] `main.dart` — async SharedPreferences init, `ProviderScope` with override
- [x] `app.dart` — `MaterialApp.router` with dark iPod theme
- [x] Core models — `Track`, `Playlist` with `fromJson`
- [x] `ApiClient` — Dio, configurable base URL, all library + playlist + sync endpoints
- [x] `serverUrlProvider` — NotifierProvider backed by SharedPreferences; rebuilds ApiClient on change
- [x] `go_router` — `StatefulShellRoute.indexedStack` (5 tabs); `/now-playing` slide-up modal
- [x] Library screen — loading/error/empty states, refresh
- [x] Search screen — 300ms debounce, AsyncValue states
- [x] Playlist screens — create/delete dialogs, reorderable detail, swipe-to-remove, add tracks sheet
- [x] Settings screen — server URL field, test connection, about

---

## P3 — Audio Playback ✅

- [x] `just_audio` — streams from `/library/track/{id}/stream`
- [x] `PlayerNotifier` — queue, auto-advance, restart-vs-skip previous, cancellable
- [x] Mini-player — persistent above nav bar; progress strip, album art, play/pause, skip next
- [x] Now-playing screen — slide-up modal; seek bar, orange play button, album art
- [x] Android: `INTERNET` + `WAKE_LOCK` permissions
- [x] macOS: `network.client` entitlement in Debug + Release
- [x] `audio_service` — background playback + lock screen controls (Android foreground service, iOS background audio, OS lock screen controls via `BaseAudioHandler`)

---

## P4 — iPod Sync ✅

- [x] `services/ipod.py` — iPod detection (scans `/Volumes`, `/media`, `/mnt`); `iPodDevice` context manager; libgpod bindings with **simulation fallback** when unavailable
- [x] `services/sync_service.py` — background daemon thread; cancellable via `threading.Event`; diff by (title, artist); playlist sync
- [x] `GET /sync/status` — iPod detection + job state, intended for 1s polling
- [x] `POST /sync/start` — starts sync job (accepts `playlist_ids`, `dry_run`)
- [x] `POST /sync/cancel` — graceful stop after current track
- [x] `SyncStatus` Dart model
- [x] `SyncNotifier` — polls backend every 1s while running; auto-stops on completion
- [x] Sync screen — iPod status card, scope selector (all/playlists), dry-run toggle, live progress, results card
- [ ] Install libgpod on Raspberry Pi: `apt-get install libgpod-dev python3-gpod` *(required for real iPod writes; simulation works without)*

---

## P5 — Polish ✅

- [x] Dark iPod-inspired theme — black scaffold, `#FF9500` orange accent, `#1C1C1E` surface
- [x] Settings screen — server URL config + test connection
- [x] **Audio visualization** — `AnimatedWaveform` custom painter in NowPlayingScreen; sinusoidal bars animate while playing, freeze when paused
- [x] **Platform-adaptive layouts** — `LayoutBuilder` breakpoint at 600px; `NavigationRail` sidebar on desktop/tablet, `NavigationBar` on mobile; PixelPod logo in rail header
- [x] **Onboarding screen** — shown on first launch (no server URL set); architecture explainer with 3-step cards; server URL input; redirects to library on save; "Skip for now" option
- [x] **TrackArt widget** — unified art widget with deterministic HSL placeholder; used in TrackTile, MiniPlayer, NowPlayingScreen
- [x] **Test suite** — 27 Flutter tests (unit + widget + integration) + 62 Python pytest tests; Jenkinsfile CI/CD pipeline for Raspberry Pi
- [x] **Repo restructure** — Flutter app in `flutter/`, backend in `server/`, Swift app in `swift/`, tests in `test/`, root keeps README/CLAUDE/Jenkinsfile

---

## Known Issues / Follow-ups

- `freezed_annotation ^2.4.0` + `freezed ^2.5.0` pinned due to Dart 3.7.2; upgrade when `flutter upgrade` brings Dart 3.8+
- Album art endpoint returns 404 for tracks with no embedded art — Flutter `errorBuilder` handles it but could show a generated placeholder instead
- Library cache is in-memory only; server restart clears it (next request re-scans)
- Playlist storage is JSON file; migrate to SQLite for libraries >10k tracks
- `just_audio` on web requires CORS headers on the streaming endpoint — add `Accept-Ranges` support for seek-over-HTTP

---

## How to Run

### Backend (local)
```bash
cd server
uv sync          # first time
.venv/bin/uvicorn main:app --reload
# API docs: http://localhost:8000/docs
```

### Backend (Docker / Raspberry Pi)
```bash
cd server
MUSIC_DIR=/path/to/music docker compose up
```

### Flutter app
```bash
cd flutter
flutter run -d macos   # or android / ios / chrome
# Then go to Settings → set server URL → Test Connection
```

### Swift app
```bash
# Open swift/PixelPod.xcodeproj in Xcode 15+
# See swift/SETUP.md for signing + deploy instructions
```

### Tests
```bash
# Flutter (unit + widget + integration)
cd flutter && flutter test

# Python backend
cd test/server && uv run --project ../../server pytest -v

# CI/CD — see Jenkinsfile at repo root
```
