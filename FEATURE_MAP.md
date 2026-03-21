# PixelPod — Feature Map

> Updated 2026-03-22. Reflects actual implemented state of the codebase.

---

## Implementation Status

### Backend (`server/`)

#### Library endpoints (`routes/library.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `GET /library` | ✅ | Sort by title/artist/album/duration. Cached; invalidated on mutations. |
| `GET /library/search` | ✅ | Query param `q`, searches title + artist + album |
| `POST /library/refresh` | ✅ | Re-scans `LIBRARY_PATH`, invalidates cache |
| `GET /library/track/{id}/art` | ✅ | Streams embedded album art, `image/jpeg` |
| `GET /library/track/{id}/stream` | ✅ | Byte-range streaming, `Accept-Ranges` support |
| `POST /library/upload` | ✅ | Multipart upload, ext validation, async write |
| `DELETE /library/track/{id}` | ✅ | Removes file + invalidates cache |
| `PATCH /library/track/{id}` | ✅ | Mutagen write: title/artist/album/year/isrc |
| `POST /library/retag` | ✅ | Start background metadata enrichment (MusicBrainz + Spotify + Cover Art) |
| `GET /library/retag/status` | ✅ | Live retag progress: `status`, `processed`, `total`, `updated`, `failed` |

#### Playlist endpoints (`routes/playlists.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `GET /playlists` | ✅ | Returns all playlists from JSON store |
| `POST /playlists` | ✅ | Creates playlist with name + optional track IDs |
| `GET /playlists/{id}` | ✅ | Returns single playlist by ID |
| `PUT /playlists/{id}` | ✅ | Full replace of name + track IDs |
| `DELETE /playlists/{id}` | ✅ | Removes from JSON store |

#### Sync endpoints (`routes/sync.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `GET /sync/status` | ✅ | iPod connection status, progress, iPod disk stats |
| `POST /sync/start` | ✅ | Queues sync job, optional playlist filter + dry-run |
| `POST /sync/cancel` | ✅ | Cancels active sync |

#### Import endpoints (`routes/import_routes.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `POST /import/playlist` | ✅ | Accepts Spotify/YouTube Music/Apple Music URLs |
| `GET /import/queue` | ✅ | Full queue state: pending/downloading/verifying/confirmed/needs_review/failed |
| `POST /import/cancel/{job_id}` | ✅ | Cancels queued or active job |
| `POST /import/retry/{job_id}/{item_id}` | ✅ | Retries a failed download item |
| `POST /import/review/{job_id}/{item_id}` | ✅ | Accept/reject low-confidence match |
| `GET /import/linked` | ✅ | Returns all linked playlists |
| `POST /import/linked` | ✅ | Creates a linked playlist for nightly auto-sync |
| `DELETE /import/linked/{id}` | ✅ | Removes a linked playlist |

#### Auth endpoints (`routes/auth.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `POST /auth/login` | ✅ | Username + Argon2 password → JWT token. Rate-limited: 5 req/min/IP. |
| `GET /auth/me` | ✅ | Validates Bearer token, returns `{username}` |
| `GET /auth/status` | ✅ | Returns `spotify_connected` + `youtube_cookies_present` |
| `GET /auth/spotify/authorize` | ✅ | Returns Spotify OAuth URL |
| `GET /auth/spotify/callback` | ✅ | Stores refresh token, redirects with `spotify_connected=true` |

#### System endpoints (`routes/system.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `GET /system/storage` | ✅ | Pi disk usage, library size + track count, format breakdown, iPod stats |
| `GET /dashboard` | ✅ | Health check: `{"status": "ok", "version": "0.2.0"}` |

#### Services

| Service | Status | Notes |
|---|---|---|
| `services/scanner.py` | ✅ | Walks `LIBRARY_PATH`, extracts ID3/FLAC/M4A tags via mutagen, ISRC extraction, LRU cache |
| `services/importer.py` | ✅ | Download job queue, yt-dlp/spotdl subprocess management, Spotify/YouTube/Apple Music flows, `--embed-metadata --embed-thumbnail` |
| `services/verifier.py` | ✅ | Chromaprint fingerprint generation via fpcalc, confidence scoring |
| `services/streaming_auth.py` | ✅ | Spotify OAuth token storage + refresh via spotipy, YouTube cookie file loading |
| `services/scheduler.py` | ✅ | APScheduler nightly auto-sync for linked playlists |
| `services/sync_service.py` | ✅ | **Rockbox-native** — direct file copy to `Music/PixelPod/` with sanitised filenames, M3U playlists |
| `services/retagger.py` | ✅ | Background metadata enrichment: Spotify queue → MusicBrainz ISRC/text → Cover Art Archive → mutagen write |
| `shared_limiter.py` | ✅ | Shared `slowapi` limiter instance (avoids circular imports) |

#### Models

| Model | Status | Notes |
|---|---|---|
| `models/track.py` — `Track` | ✅ | id, title, artist, album, duration, format, filePath, trackNumber, year, isrc |
| `models/track.py` — `TrackUpdate` | ✅ | title?, artist?, album?, year?, isrc? — all Optional |
| `models/playlist.py` | ✅ | id, name, trackIds, createdAt, updatedAt |
| `models/import_job.py` | ✅ | ImportJob, DownloadItem, QueueStatus, DownloadItemStatus |
| `models/linked_playlist.py` | ✅ | LinkedPlaylist with source URL, service, pixelpodPlaylistId, lastSynced |

#### Infrastructure

| Item | Status | Notes |
|---|---|---|
| FastAPI app + lifespan | ✅ | Startup: load queue + resume jobs + start scheduler. Shutdown: stop scheduler. |
| CORS middleware | ✅ | `*` origins — LAN-only, self-hosted |
| `slowapi` rate limiting | ✅ | Login endpoint: 5 attempts/min/IP |
| `Dockerfile` | ✅ | python:3.12-slim, uv, ffmpeg, libchromaprint-tools, Chromaprint shim |
| `docker-compose.yml` | ✅ | Production — port 8000, `registry.lan:5000/pixelpod-server:latest`, rslave iPod mount |
| `docker-compose.staging.yml` | ✅ | Staging — port 8010 (API) + 8011 (Flutter Web via Nginx) |
| `nginx-staging.conf` | ✅ | SPA routing, asset caching, gzip |
| `pyproject.toml` | ✅ | uv-managed; python-jose, argon2-cffi, slowapi, pytest-cov, pytest-json-report added |

---

### Flutter App (`flutter/`)

#### Screens

| Screen | Status | Notes |
|---|---|---|
| Login | ✅ | Username/password form, JWT auth, rate-limit error handling, orange/black design |
| Onboarding | ✅ | Welcome + setup steps; URL configured at build time, not in UI |
| Library | ✅ | Track list, refresh, upload FAB, long-press → track detail. Hides "Unknown Artist/Album" |
| Track Detail / Edit | ✅ | Edit title/artist/album/year/isrc, PATCH on save, DELETE with confirm |
| Upload | ✅ | FilePicker (mp3/flac/m4a/ogg/wav/aac), Dio multipart |
| Search | ✅ | Debounced search against `/library/search` |
| Playlists | ✅ | List all playlists, tap to open detail |
| Playlist Detail | ✅ | Track list, play queue from playlist |
| Sync | ✅ | iPod sync status, start/cancel, 1s polling, library/playlist mode selector (RadioGroup) |
| Settings | ✅ | Music Import, Storage, Fix Metadata (retag + live progress), Spotify connection, Sign Out |
| Import | ✅ | URL paste, live download queue, job cards, review queue |
| Storage | ✅ | Pi disk usage bar, library stats + by-format badges, iPod capacity bar |
| Now Playing | ✅ | Full-screen player with art, controls, seek bar. Hides "Unknown Album" |

#### Core

| Module | Status | Notes |
|---|---|---|
| `core/api/api_client.dart` | ✅ | All endpoints + `login()`. `AuthInterceptor` adds Bearer token, handles 401. |
| `core/api/auth_interceptor.dart` | ✅ | Dio interceptor: injects Bearer header, calls `onUnauthorized` on 401 |
| `core/models/` | ✅ | track, track_update, playlist, sync_status, import_job, storage_info, auth_status, linked_playlist |
| `core/router/router.dart` | ✅ | go_router, auth redirect guard (`/login`), all routes registered |
| `core/providers/settings_provider.dart` | ✅ | Server URL from `--dart-define=SERVER_URL` (build-time constant, not stored in UI) |
| `core/providers/api_client_provider.dart` | ✅ | Injects token getter + logout callback into ApiClient |

#### Providers

| Provider | Status | Notes |
|---|---|---|
| `features/auth/providers/auth_token_provider.dart` | ✅ | AsyncNotifier — loads JWT from SharedPreferences; `setToken()` / `logout()` |
| `features/library/providers/library_provider.dart` | ✅ | AsyncNotifier, `refresh()`, `deleteTrack()`, `updateTrack()` |
| `features/playlists/providers/playlists_provider.dart` | ✅ | |
| `features/player/providers/player_provider.dart` | ✅ | `playTrack()`, `playQueue()`, `pause/resume/seek` |
| `features/import/providers/import_provider.dart` | ✅ | `importUrl()`, `cancel()`, `review()`, auto-polling |
| `features/storage/providers/storage_provider.dart` | ✅ | FutureProvider |
| `features/settings/providers/auth_provider.dart` | ✅ | FutureProvider for Spotify status |

#### Dependencies (`pubspec.yaml`)

| Package | Version | Purpose |
|---|---|---|
| `flutter_riverpod` | ^2.5.0 | State management |
| `go_router` | ^13.0.0 | Navigation |
| `dio` | ^5.4.0 | HTTP client |
| `just_audio` | ^0.9.36 | Audio playback |
| `audio_service` | ^0.18.12 | Background audio + lock screen controls |
| `shared_preferences` | ^2.2.0 | JWT token persistence (SharedPreferences — web-compatible) |
| `file_picker` | ^8.1.0 | File upload picker |
| `url_launcher` | ^6.3.0 | Open Spotify OAuth URL in browser |
| `freezed_annotation` | ^2.4.0 | Model codegen |

---

### Swift App (`swift/`)

| Item | Status | Notes |
|---|---|---|
| Xcode project | ✅ | iOS 17+, free Apple Dev account, see `swift/SETUP.md` |
| APIClient | ✅ | URLSession-based, all PixelPod endpoints |
| Library / Browse screens | ✅ | Native SwiftUI |
| Audio playback | ✅ | AVFoundation |
| Upload + metadata edit | ✅ | |
| Sync screen | ✅ | |
| Import screen | ✅ | |

---

### CI/CD & Infrastructure

| Item | Status | Notes |
|---|---|---|
| `Jenkinsfile` | ✅ | Full pipeline: Flutter analyze + tests + coverage → screenshots → Python tests + coverage → APK → Flutter Web → Podman image → staging deploy → email → input → production |
| `scripts/deploy-pixelpod.sh` | ✅ | Build/push/deploy via Podman. Args: `staging`, `production`, `all` |
| `scripts/imap_watcher.py` | ✅ | IMAP poller: listens for `DEPLOY PROD <N>` reply, calls Jenkins API to approve input step |
| `scripts/pixelpod-imap-watcher.service` | ✅ | systemd unit — runs IMAP watcher on boot |
| `server/docker-compose.staging.yml` | ✅ | Staging API on port 8010, Flutter Web on port 8011 |
| `server/nginx-staging.conf` | ✅ | Nginx config for Flutter Web SPA |
| Local registry | ✅ | `registry.lan:5000` (from ci-cd-rpi stack) |
| Jenkins on RPi | ✅ | Port 8080, Podman socket mounted |
| Email notifications | ✅ | Zoho SMTP via Jenkins emailext — includes test results, coverage %, UI screenshots, APK link, staging URL, production approval instructions |
| Production approval | ✅ | Jenkins `input()` step OR email reply with `DEPLOY PROD <N>` codephrase |

---

### Tests (`test/`)

#### Server (pytest)

| Suite | Tests | Status |
|---|---|---|
| `unit/test_scanner.py` | ~10 | ✅ |
| `unit/test_verifier.py` | 11 | ✅ |
| `unit/test_importer.py` | 16 | ✅ |
| `unit/test_scheduler.py` | 7 | ✅ |
| `unit/test_models.py` | — | ✅ |
| `unit/test_storage.py` | — | ✅ |
| `integration/test_library_routes.py` | ~20 | ✅ |
| `integration/test_library_upload_delete_patch.py` | 13 | ✅ |
| `integration/test_playlists_routes.py` | ~15 | ✅ |
| `integration/test_sync_routes.py` | ~10 | ✅ |
| `integration/test_auth_routes.py` | 6 | ✅ |
| `integration/test_system_routes.py` | 6 | ✅ |
| `integration/test_import_routes.py` | 17 | ✅ |

Run: `cd server && uv run pytest ../test/server/ -v --cov=. --cov-report=html`

#### Flutter (flutter_test)

| Suite | Tests | Status |
|---|---|---|
| `test/unit/models/track_test.dart` | — | ✅ |
| `test/unit/models/sync_status_test.dart` | — | ✅ |
| `test/unit/providers/settings_provider_test.dart` | 3 | ✅ |
| `test/widget/animated_waveform_test.dart` | — | ✅ |
| `test/widget/track_tile_test.dart` | 3 | ✅ |
| `test/widget/track_art_test.dart` | — | ✅ |
| `test/widget/mini_player_test.dart` | — | ✅ |
| `test/screenshots/screenshot_test.dart` | 3 | ✅ Golden PNGs |

Run: `cd flutter && flutter test test/unit/ test/widget/`
Screenshots: `flutter test --update-goldens test/screenshots/`

---

## Remaining / Future

| Item | Priority | Notes |
|---|---|---|
| iOS `.ipa` build | Medium | Requires macOS — add via Codemagic API or Mac Jenkins agent |
| Swift app: login screen | Medium | Needs JWT auth to match backend |
| Prometheus scraping for PixelPod API | Low | `/metrics` endpoint |
| Multi-user auth | Low | Single admin user sufficient for self-hosted |
| HTTPS via Caddy | Low | Add to staging docker-compose for Let's Encrypt |
