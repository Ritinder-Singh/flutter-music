# PixelPod — Feature Map

> Updated 2026-03-21. Reflects actual implemented state of the codebase.

---

## Implementation Status

### Backend (`server/`)

#### Library endpoints (`routes/library.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `GET /library` | ✅ Implemented | Sort by title/artist/album/duration. Cached; invalidated on mutations. |
| `GET /library/search` | ✅ Implemented | Query param `q`, searches title + artist + album |
| `GET /library/refresh` | ✅ Implemented | Re-scans `LIBRARY_PATH`, invalidates cache |
| `GET /library/track/{id}/art` | ✅ Implemented | Streams embedded album art, `image/jpeg` |
| `GET /library/track/{id}/stream` | ✅ Implemented | Byte-range streaming, `Accept-Ranges` support |
| `POST /library/upload` | ✅ Implemented | Multipart upload, ext validation, async write, 201/409/415/422 |
| `DELETE /library/track/{id}` | ✅ Implemented | Removes file + invalidates cache, 204/404/500 |
| `PATCH /library/track/{id}` | ✅ Implemented | Mutagen easy=True write, title/artist/album/year/isrc, 200/404/422 |

#### Playlist endpoints (`routes/playlists.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `GET /playlists` | ✅ Implemented | Returns all playlists from JSON store |
| `POST /playlists` | ✅ Implemented | Creates playlist with name + optional track IDs |
| `GET /playlists/{id}` | ✅ Implemented | Returns single playlist by ID |
| `PUT /playlists/{id}` | ✅ Implemented | Full replace of name + track IDs |
| `DELETE /playlists/{id}` | ✅ Implemented | Removes from JSON store |

#### Sync endpoints (`routes/sync.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `GET /sync/status` | ✅ Implemented | iPod connection status, progress, iPod disk stats |
| `POST /sync/start` | ✅ Implemented | Queues sync job, optional playlist filter + dry-run |
| `POST /sync/cancel` | ✅ Implemented | Cancels active sync |

#### Import endpoints (`routes/import.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `POST /import/playlist` | ✅ Implemented | Accepts Spotify/YouTube Music/Apple Music URLs, queues downloads |
| `GET /import/queue` | ✅ Implemented | Full queue state: pending, downloading, verifying, confirmed, needs_review, failed |
| `POST /import/cancel/{job_id}` | ✅ Implemented | Cancels queued or active job |
| `POST /import/retry/{job_id}/{item_id}` | ✅ Implemented | Retries a failed download item |
| `POST /import/review/{job_id}/{item_id}` | ✅ Implemented | Accept/reject low-confidence match |
| `GET /import/linked` | ✅ Implemented | Returns all linked playlists |
| `POST /import/linked` | ✅ Implemented | Creates a linked playlist for auto-sync |
| `DELETE /import/linked/{id}` | ✅ Implemented | Removes a linked playlist |

#### Auth endpoints (`routes/auth.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `GET /auth/status` | ✅ Implemented | Returns `spotify_connected` + `youtube_cookies_present` |
| `GET /auth/spotify/authorize` | ✅ Implemented | Returns Spotify OAuth URL |
| `GET /auth/spotify/callback` | ✅ Implemented | Stores refresh token, redirects with `spotify_connected=true` |

#### System endpoints (`routes/system.py`)

| Endpoint | Status | Notes |
|---|---|---|
| `GET /system/storage` | ✅ Implemented | Pi disk usage, library size + track count + by-format breakdown, iPod stats |

#### Services

| Service | Status | Notes |
|---|---|---|
| `services/scanner.py` | ✅ Implemented | Walks `LIBRARY_PATH`, extracts ID3/FLAC/M4A tags via mutagen, ISRC extraction, LRU cache |
| `services/importer.py` | ✅ Implemented | Download job queue, spotdl/yt-dlp subprocess management, Spotify/YouTube/Apple Music flows, duplicate detection, in-flight recovery |
| `services/verifier.py` | ✅ Implemented | Chromaprint fingerprint generation via fpcalc, bit-level fingerprint comparison, confidence scoring |
| `services/streaming_auth.py` | ✅ Implemented | Spotify OAuth token storage + refresh via spotipy, YouTube cookie file loading |
| `services/scheduler.py` | ✅ Implemented | APScheduler nightly auto-sync jobs, linked playlist registry persistence |

#### Models

| Model | Status | Notes |
|---|---|---|
| `models/track.py` — `Track` | ✅ Implemented | id, title, artist, album, duration, format, filePath, trackNumber, year, isrc |
| `models/track.py` — `TrackUpdate` | ✅ Implemented | title?, artist?, album?, year?, isrc? — all Optional |
| `models/playlist.py` | ✅ Implemented | id, name, trackIds, createdAt, updatedAt |
| `models/import_job.py` | ✅ Implemented | ImportJob, DownloadItem, QueueStatus, DownloadItemStatus |
| `models/linked_playlist.py` | ✅ Implemented | LinkedPlaylist with source URL, service, pixelpodPlaylistId, lastSynced |

#### Infrastructure

| Item | Status | Notes |
|---|---|---|
| FastAPI app + lifespan | ✅ Implemented | Startup: load queue + start scheduler. Shutdown: stop scheduler. |
| CORS middleware | ✅ Implemented | `*` origins, expose Content-Range/Accept-Ranges headers |
| `pyproject.toml` | ✅ Implemented | uv-managed; aiofiles, mutagen, spotipy, yt-dlp, apscheduler, pyacoustid listed |
| Docker | ⚠️ Pending | No `Dockerfile` or `docker-compose.yml` yet |

---

### Flutter App (`flutter/`)

#### Screens

| Screen | Status | Notes |
|---|---|---|
| Onboarding | ✅ Implemented | Server URL entry, saves to SharedPreferences |
| Library | ✅ Implemented | Track list, refresh button, upload FAB, long-press → track detail |
| Track Detail / Edit | ✅ Implemented | Edit title/artist/album/year/isrc, PATCH on save, DELETE with confirm dialog |
| Upload | ✅ Implemented | FilePicker (mp3/flac/m4a/ogg/wav/aac), Dio multipart, success/error state |
| Search | ✅ Implemented | Debounced search against `GET /library/search` |
| Playlists | ✅ Implemented | List all playlists, tap to open detail |
| Playlist Detail | ✅ Implemented | Track list, play queue from playlist |
| Sync | ✅ Implemented | iPod sync status, start/cancel, 1s polling loop |
| Settings | ✅ Implemented | Server URL save/test, Music Import shortcut, Storage shortcut, Spotify connection status |
| Import | ✅ Implemented | URL paste, download queue live view, job cards, review queue (accept/reject) |
| Storage | ✅ Implemented | Pi disk usage bar, library stats + by-format badges, iPod capacity bar |
| Now Playing | ✅ Implemented | Full-screen player with art, controls, seek bar |

#### Core

| Module | Status | Notes |
|---|---|---|
| `core/api/api_client.dart` | ✅ Implemented | All endpoints — library CRUD, upload, playlists, sync, import, auth, storage, art/stream URLs |
| `core/models/track.dart` | ✅ Implemented | Includes `isrc` field |
| `core/models/track_update.dart` | ✅ Implemented | Optional fields, `toJson()` skips null |
| `core/models/playlist.dart` | ✅ Implemented | |
| `core/models/sync_status.dart` | ✅ Implemented | |
| `core/models/import_job.dart` | ✅ Implemented | ImportJob, DownloadItem, QueueStatus enums |
| `core/models/storage_info.dart` | ✅ Implemented | `formatBytes()`, `piUsedFraction` |
| `core/models/auth_status.dart` | ✅ Implemented | |
| `core/models/linked_playlist.dart` | ✅ Implemented | |
| `core/router/router.dart` | ✅ Implemented | go_router, onboarding gate, all routes registered |
| `core/providers/settings_provider.dart` | ✅ Implemented | SharedPreferences-backed server URL |
| `core/providers/api_client_provider.dart` | ✅ Implemented | Dio client, injected via Riverpod |

#### Providers

| Provider | Status | Notes |
|---|---|---|
| `library/providers/library_provider.dart` | ✅ Implemented | AsyncNotifier, `refresh()`, `deleteTrack()`, `updateTrack()` |
| `playlists/providers/playlists_provider.dart` | ✅ Implemented | |
| `player/providers/player_provider.dart` | ✅ Implemented | `playTrack()`, `playQueue()`, `pause/resume/seek` |
| `import/providers/import_provider.dart` | ✅ Implemented | `importUrl()`, `cancel()`, `review()`, auto-polling |
| `storage/providers/storage_provider.dart` | ✅ Implemented | FutureProvider |
| `settings/providers/auth_provider.dart` | ✅ Implemented | FutureProvider for Spotify status |

#### Dependencies (`pubspec.yaml`)

| Package | Status |
|---|---|
| `flutter_riverpod` | ✅ |
| `riverpod_annotation` | ✅ |
| `go_router` | ✅ |
| `dio` | ✅ |
| `just_audio` | ✅ |
| `audio_service` | ✅ |
| `shared_preferences` | ✅ |
| `file_picker` | ✅ |
| `cached_network_image` | ✅ |

---

### Swift App (`swift/`)

| Item | Status | Notes |
|---|---|---|
| Xcode project structure | ⚠️ Pending | Phase 5–8 of the implementation plan — not yet started |
| Core models + APIClient | ⚠️ Pending | |
| Library / Browse screens | ⚠️ Pending | |
| Audio playback | ⚠️ Pending | |
| Upload + metadata edit | ⚠️ Pending | |
| Sync screen | ⚠️ Pending | |
| Import screen | ⚠️ Pending | |

---

### Tests (`test/`)

| Suite | Tests | Status |
|---|---|---|
| `unit/test_scanner.py` | ~10 | ✅ Passing |
| `unit/test_verifier.py` | 11 | ✅ Passing |
| `unit/test_importer.py` | 16 | ✅ Passing |
| `unit/test_scheduler.py` | 7 | ✅ Passing |
| `integration/test_library_routes.py` | ~20 | ✅ Passing |
| `integration/test_library_upload_delete_patch.py` | 13 | ✅ Passing |
| `integration/test_playlist_routes.py` | ~15 | ✅ Passing |
| `integration/test_sync_routes.py` | ~10 | ✅ Passing |
| `integration/test_auth_routes.py` | 6 | ✅ Passing |
| `integration/test_system_routes.py` | 6 | ✅ Passing |
| `integration/test_import_routes.py` | 17 | ✅ Passing |
| **Total** | **138** | ✅ All passing |

---

## What's Left

| Item | Priority | Notes |
|---|---|---|
| `Dockerfile` + `docker-compose.yml` for server | Medium | Pi deployment |
| Swift app (Phases 5–8) | Medium | Full native iOS client |
| Flutter widget tests | Low | Widget-level test coverage |
