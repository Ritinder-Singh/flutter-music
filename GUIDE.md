# PixelPod — Complete Guide

> Everything you need to set up, run, and use PixelPod end to end.

---

## Table of Contents

1. [What is PixelPod?](#1-what-is-pixelpod)
2. [System Overview](#2-system-overview)
3. [Server Setup](#3-server-setup)
4. [Authentication Setup](#4-authentication-setup)
5. [Flutter App — Build & Run](#5-flutter-app--build--run)
6. [Swift App (iOS)](#6-swift-app-ios)
7. [First Use — Onboarding Flow](#7-first-use--onboarding-flow)
8. [Library Management](#8-library-management)
9. [Music Import](#9-music-import)
10. [Fix Track Metadata](#10-fix-track-metadata)
11. [iPod Sync (Rockbox)](#11-ipod-sync-rockbox)
12. [Audio Playback](#12-audio-playback)
13. [Playlists](#13-playlists)
14. [Streaming Services (Spotify)](#14-streaming-services-spotify)
15. [CI/CD Pipeline (Raspberry Pi + Jenkins)](#15-cicd-pipeline-raspberry-pi--jenkins)
16. [Staging vs Production](#16-staging-vs-production)
17. [Email Notifications & Production Approval](#17-email-notifications--production-approval)
18. [Environment Variables Reference](#18-environment-variables-reference)
19. [API Reference](#19-api-reference)

---

## 1. What is PixelPod?

PixelPod is a self-hosted music management system for iPod owners. It replaces iTunes/Finder with:

- A **Flutter app** (Android, iOS, macOS, Windows, Linux, Web) for managing your library and syncing to your iPod
- A **native SwiftUI iPhone app** as a second first-class iOS client
- A **FastAPI backend** that runs on your own hardware (Raspberry Pi, NAS, etc.) and never sends your music to the cloud

### Key capabilities

| Feature | How |
|---|---|
| Browse & search your library | Flutter/Swift UI → FastAPI → local files |
| Import from Spotify, YouTube Music, Apple Music | yt-dlp + spotdl + Chromaprint verification |
| Fix messy metadata + album art | MusicBrainz + Cover Art Archive + Spotify lookup |
| Sync to iPod | Rockbox-native direct file copy (no iTunes DB) |
| Stream audio in-app | Byte-range HTTP streaming + background playback |
| CI/CD + automated builds | Jenkins on Raspberry Pi, Podman containers |

---

## 2. System Overview

```
┌─────────────────────────────────────────────────────────────┐
│                      Your Network (LAN)                      │
│                                                              │
│   Flutter App          Swift App (iOS)                       │
│   (6 platforms)              │                               │
│        │                     │                               │
│        └──────────┬──────────┘                               │
│                   │  HTTP (local network)                     │
│                   ▼                                          │
│      ┌────────────────────────┐                              │
│      │  FastAPI Backend       │  port 8000 (prod)            │
│      │  Raspberry Pi / Docker │  port 8010 (staging)         │
│      └────────────┬───────────┘                              │
│                   │                                          │
│         ┌─────────┴──────────┐                               │
│         ▼                    ▼                               │
│   /music (library)    /media (iPod mount)                    │
│                                                              │
│   Jenkins (port 8080) ─── registry.lan:5000                  │
│   Prometheus (9090) ────── Grafana (3000)                    │
└─────────────────────────────────────────────────────────────┘
```

### Monorepo layout

```
PixelPod/
├── flutter/          Flutter app (Android, iOS, macOS, Windows, Linux, Web)
├── server/           Python FastAPI backend
│   ├── routes/       API route handlers
│   ├── services/     Business logic (scanner, importer, sync, retagger…)
│   ├── models/       Pydantic data models
│   ├── docker-compose.yml           Production deployment
│   └── docker-compose.staging.yml   Staging deployment
├── swift/            Native SwiftUI iPhone app (iOS 17+)
├── test/
│   ├── server/       pytest integration + unit tests
│   └── (flutter tests are in flutter/test/)
├── scripts/
│   ├── deploy-pixelpod.sh           Build + deploy via Podman
│   ├── imap_watcher.py              Email reply → production deploy
│   └── pixelpod-imap-watcher.service  systemd unit
├── Jenkinsfile       CI/CD pipeline definition
├── FEATURE_MAP.md    Detailed implementation status
└── GUIDE.md          ← You are here
```

---

## 3. Server Setup

### Option A — Local development

```bash
cd server
uv sync                              # install all deps into .venv
cp .env.example .env                 # fill in credentials (see §18)
uv run uvicorn main:app --reload     # starts at http://localhost:8000
```

API docs auto-generated at `http://localhost:8000/docs`

### Option B — Docker / Podman (Raspberry Pi, recommended)

```bash
cd server

# Edit .env with your Spotify credentials, JWT secret, etc.
cp .env.example .env && nano .env

# Build and start (production)
docker compose up -d --build
# OR with Podman:
podman-compose up -d --build

# Verify it's healthy
curl http://localhost:8000/dashboard
# → {"status": "ok", "version": "0.2.0"}
```

**Important mount points:**

| Path in container | What to put there |
|---|---|
| `/music` | Your audio library (MP3, FLAC, M4A, etc.) |
| `/data` | Persistent state (playlists, import queue, auth tokens) — named volume |
| `/media` | Host `/media` or `/run/media` for iPod USB passthrough |

Override the music directory:
```bash
MUSIC_DIR=/home/pi/Music docker compose up -d
```

Override the iPod media root (some distros use `/run/media`):
```bash
IPOD_MEDIA_ROOT=/run/media docker compose up -d
```

### Staging server

```bash
cd server
podman-compose -f docker-compose.staging.yml up -d
# API:       http://localhost:8010
# Flutter Web: http://localhost:8011
```

---

## 4. Authentication Setup

The web app (and optionally all clients) requires a login before accessing any data.

### Generate credentials

```bash
# 1. Generate a JWT secret
python3 -c "import secrets; print(secrets.token_hex(32))"
# → copy this into JWT_SECRET in your .env

# 2. Generate an Argon2 password hash for your admin password
cd server
uv run python3 -c "from argon2 import PasswordHasher; print(PasswordHasher().hash('your_password_here'))"
# → copy the $argon2... string into ADMIN_PASSWORD_HASH in your .env
```

### Add to `.env`

```env
JWT_SECRET=<64-char hex from step 1>
ADMIN_USERNAME=admin              # change if you want a different username
ADMIN_PASSWORD_HASH=<$argon2...>  # hash from step 2
```

### How it works

- `POST /auth/login` — accepts `{username, password}`, returns a 24-hour JWT
- The Flutter app stores the token in SharedPreferences and adds `Authorization: Bearer <token>` to every API request
- On 401, the app clears the token and redirects to the login screen
- Login is rate-limited to 5 attempts per minute per IP
- **Sign out** is available in Settings → Account → Sign Out

### Mobile/desktop apps

The Flutter Android/iOS/desktop builds can use the same auth. The login screen appears automatically on first launch (or after sign-out). For local LAN use only, you can skip auth by not setting `ADMIN_PASSWORD_HASH` — the server will return 503 on login attempts and the app will skip the login gate (not recommended for public staging).

---

## 5. Flutter App — Build & Run

### Prerequisites

- Flutter SDK `^3.7.0` (tested on 3.38.1)
- Android SDK (for APK builds)
- Xcode 15+ (for iOS/macOS builds)

### Development run

```bash
cd flutter
flutter pub get
flutter run -d macos          # macOS
flutter run -d chrome         # Flutter Web (browser)
flutter run -d <device-id>    # Android or iOS device
```

The app will use `http://localhost:8000` as the default server URL.

### Build with a custom server URL

The server URL is baked in at build time — there's no URL field in the settings UI.

```bash
# Android APK
flutter build apk --release \
  --dart-define=SERVER_URL=http://192.168.1.10:8000

# iOS (requires macOS + Xcode)
flutter build ios --release \
  --dart-define=SERVER_URL=http://192.168.1.10:8000

# Flutter Web
flutter build web --release \
  --dart-define=SERVER_URL=http://192.168.1.10:8000
# then serve build/web/ with any static file server

# macOS
flutter build macos --release \
  --dart-define=SERVER_URL=http://192.168.1.10:8000
```

Replace `192.168.1.10:8000` with your Raspberry Pi's IP and port.

### Run tests

```bash
cd flutter

# All unit + widget tests
flutter test test/unit/ test/widget/

# With coverage report
flutter test test/unit/ test/widget/ --coverage
genhtml coverage/lcov.info -o coverage/html
open coverage/html/index.html

# Regenerate UI screenshot goldens
flutter test --update-goldens test/screenshots/
```

---

## 6. Swift App (iOS)

### Open in Xcode

```bash
open swift/PixelPod.xcodeproj
```

See `swift/SETUP.md` for signing configuration (works with a free Apple Developer account).

The Swift app connects to the same backend as the Flutter app. Set your server IP in the app's Settings screen or configure it at the source level in `swift/PixelPod/Shared/APIClient.swift`.

---

## 7. First Use — Onboarding Flow

1. Open the app. You'll be redirected to the **Login** screen automatically.
2. Enter the username and password you configured in §4.
3. After signing in, the app shows the **Library** screen (empty on first run).
4. The onboarding screen (`/onboarding`) explains the setup steps if you navigate to it manually.

---

## 8. Library Management

### Browsing

- The **Library** tab shows all tracks in your music directory, sorted by title
- Tap any track to open the **Now Playing** full-screen player
- Long-press a track to open the **Track Detail / Edit** screen

### Adding music

| Method | How |
|---|---|
| Upload a file | Tap the **+** FAB on the Library screen, pick an audio file |
| Import from Spotify/YT | See §9 (Music Import) |
| Drop files in `/music` | Tap the **Refresh** button (↺) to re-scan |

Supported formats: `mp3`, `flac`, `m4a`, `ogg`, `wav`, `aac`

### Editing metadata

Long-press a track → Track Detail → tap any field to edit → **Save**

Editable fields: Title, Artist, Album, Year, ISRC

### Deleting a track

Long-press → Track Detail → red **Delete** button → confirm

---

## 9. Music Import

PixelPod can download full playlists from streaming services.

### Supported sources

| Service | Format |
|---|---|
| Spotify | `https://open.spotify.com/playlist/...` |
| YouTube Music | `https://music.youtube.com/playlist?list=...` |
| Apple Music | `https://music.apple.com/.../playlist/...` |

### How to import

1. Go to **Settings → Music → Music Import** (or navigate to the Import screen)
2. Paste a playlist URL
3. Tap **Import**
4. Watch live download progress in the queue

### Download quality

- Audio is downloaded as M4A (best quality available)
- Metadata and thumbnail art are embedded during download (`--embed-metadata --embed-thumbnail`)
- Chromaprint fingerprinting verifies each track against the Spotify catalogue

### Review queue

Tracks with low fingerprint confidence appear in the **Review** queue. Tap **Accept** or **Reject** for each.

### Linked playlists (auto-sync)

In the Import screen, tap **Link Playlist** to create a linked playlist. It will be re-downloaded nightly by the APScheduler job and new tracks will appear in your library automatically.

### Concurrent downloads

Set `MAX_CONCURRENT_DOWNLOADS` in your `.env` (default: 5):
```env
MAX_CONCURRENT_DOWNLOADS=5
```

---

## 10. Fix Track Metadata

Downloaded tracks sometimes have incorrect or missing tags (artist shows as "Unknown Artist", no album art, etc.). The retagger fixes this automatically.

### How to run

1. Open **Settings → Library Metadata → Fix Track Metadata**
2. Tap **Fix Metadata + Album Art**
3. Watch the live progress bar (updates every 3 seconds)

### What it does (in order)

1. Checks `data/queue.json` for original Spotify title/artist/ISRC (most accurate source)
2. Parses YouTube title with regex to extract clean title + artist
3. Looks up track on **MusicBrainz** via ISRC (`/isrc/{isrc}`) or text search
4. Downloads album art from **Cover Art Archive** (`/release/{mbid}/front`)
5. Writes all tags back to the file with mutagen (ID3 for MP3, MP4Cover for M4A)
6. Refreshes the library cache so new tags appear immediately

### Rate limits

MusicBrainz allows 1 request/second. The retagger respects this automatically (~9 min for 541 tracks).

---

## 11. iPod Sync (Rockbox)

PixelPod syncs to iPods running **Rockbox firmware** (not stock Apple firmware). Rockbox reads audio files directly from the filesystem — no iTunes DB required.

### Prerequisites

1. Install [Rockbox](https://www.rockbox.org/) on your iPod
2. Connect the iPod via USB to the machine running the server (Raspberry Pi)
3. The iPod must be mounted and readable at `/media/<username>/<iPod-name>/` (or wherever your distro mounts USB devices)

### First-time Docker setup

If running via Docker/Podman, ensure the container sees the iPod mount:

```bash
# Check if the iPod is visible inside the container:
docker exec pixelpod-pixelpod-server-1 ls /media/
# Should show your iPod's mount folder

# If not, recreate the container (NOT just restart):
docker compose down && docker compose up -d
```

The `rslave` bind propagation in `docker-compose.yml` ensures new USB mounts made on the host after container start are visible inside the container.

### Running a sync

1. Open the **Sync** tab in the Flutter app
2. Choose **Entire library** or **Selected playlists**
3. Tap **Start Sync**
4. Watch the progress bar

Sync copies files to `Music/PixelPod/` on the iPod as `Artist - Title.ext`. Existing files are skipped (by filename match). Files no longer in the library are removed on a full sync.

### After sync — Rockbox database update

Rockbox must rebuild its database to see new files:
- On the iPod: **Settings → Database → Initialize Now**
- Or enable **Auto Update** in Rockbox database settings

### M3U playlists

Playlists are written as `.m3u` files to the iPod's `Playlists/PixelPod/` folder. Rockbox reads these natively.

---

## 12. Audio Playback

The Flutter app streams audio directly from your server — no files are downloaded to the device.

- Tap any track in the library to start playback
- The **Mini Player** bar appears at the bottom of all screens
- Tap the mini player to open the full **Now Playing** screen
- Supports: play/pause, seek, next/previous in queue
- **Background playback** and **lock screen controls** are supported on all platforms via `audio_service`

---

## 13. Playlists

### Creating a playlist

1. Go to the **Playlists** tab
2. Tap **+** → enter a name → **Create**

### Adding tracks to a playlist

From Track Detail (long-press a track) → **Add to Playlist**

### Playing a playlist

Playlists tab → tap a playlist → **Play All**

---

## 14. Streaming Services (Spotify)

### Connect Spotify

1. Go to **Settings → Streaming Services → Spotify**
2. Tap the tile — the Spotify OAuth URL opens in your browser
3. Log in and authorize PixelPod
4. The tile shows **Connected** (green checkmark) once authorized

### What Spotify is used for

| Feature | Detail |
|---|---|
| Import playlists | Downloads tracks found in a Spotify playlist via yt-dlp |
| Metadata enrichment | Looks up artist/album/ISRC in the retagger pipeline |
| Fingerprint reference audio | Used during import verification |

### Revoking access

Delete `data/spotify_tokens.json` from the server's data volume.

---

## 15. CI/CD Pipeline (Raspberry Pi + Jenkins)

PixelPod integrates with the [ci-cd-rpi](https://github.com/Ritinder-Singh/ci-cd-rpi) automation stack.

### What the pipeline does on every push to `main`

```
1. Flutter pub get + analyze (--fatal-warnings)
2. Flutter unit + widget tests with coverage report
3. Flutter UI screenshots (golden PNG files)
4. Python: install deps with uv
5. Python: pytest + coverage (HTML + XML + JUnit XML)
6. Flutter: build APK (archived as artifact)
7. Flutter: build Web (for staging)
8. Podman: build + push server image → registry.lan:5000/pixelpod-server:staging
9. Deploy staging (API on :8010, Web on :8011)
10. Health check staging API (/dashboard)
11. Send notification email (see §17)
12. PAUSE — await production approval (Jenkins input step or email reply)
13. Tag image as :latest, push to registry
14. Deploy production (API on :8000)
```

### One-time Jenkins setup

In Jenkins UI (`http://rpi-ip:8080`):

1. **SMTP**: Manage Jenkins → System → E-mail Notification
   - SMTP server: `smtp.zoho.com`
   - Port: `587`, Use TLS: ✓
   - Credentials: add a Username/Password credential named `zoho-smtp-creds`

2. **Jenkins API token**: Your profile → Security → Generate API Token
   - Add as a credential named `jenkins-api-token`
   - Put the token in `JENKINS_TOKEN` in your `.env`

3. **Pipeline job**: New Item → Pipeline → SCM: Git → your repo URL → Branch: `*/main`

4. **Environment variables** (set in Jenkins job config or `.env`):
   - `NOTIFY_EMAIL`, `STAGING_URL`, `SERVER_URL_STAGING`, `SERVER_URL_PROD`, `WEB_STAGING_DIR`

### Running the deploy script manually

```bash
# Deploy only staging
./scripts/deploy-pixelpod.sh staging

# Deploy only production
./scripts/deploy-pixelpod.sh production

# Full deploy (staging then production)
./scripts/deploy-pixelpod.sh all
```

---

## 16. Staging vs Production

| | Production | Staging |
|---|---|---|
| API port | 8000 | 8010 |
| Flutter Web port | — | 8011 |
| Image tag | `:latest` | `:staging` |
| Data volume | `pixelpod_data` | `pixelpod_data_staging` |
| Music library | read-write | read-only (shared) |
| Debug logging | off | on |
| Promoted via | Jenkins input / email | automatic on every `main` push |

### Access staging

```
API:         http://your-rpi-ip:8010
Flutter Web: http://your-rpi-ip:8011
```

For a public URL with your own domain, point a DNS record (e.g. `staging.pixelpod.yourdomain.com`) to your RPi and set up port forwarding or a reverse proxy.

---

## 17. Email Notifications & Production Approval

After every build, Jenkins sends an HTML email to `NOTIFY_EMAIL` containing:

- ✅/❌ Build status banner
- Test results table (Python + Flutter — passed/failed/skipped)
- Code coverage percentages (Python + Dart)
- UI screenshots (attached + inline image links)
- Download APK button
- View Staging button
- Instructions to promote to production

### Promoting to production

**Option A — Jenkins UI:**
Click the "Approve in Jenkins" button in the notification email, or go to `http://rpi-ip:8080/job/pixelpod/<N>/input` and click **Deploy to Production**.

**Option B — Email reply (codephrase):**
Reply to the notification email with:
```
DEPLOY PROD <build-number>
```
Example: `DEPLOY PROD 42`

The IMAP watcher service polls your Zoho inbox every 60 seconds, detects the reply from your authorized email address, and calls the Jenkins API to approve the deployment.

> **Security:** Only emails from `NOTIFY_EMAIL` (the recipient address) are trusted. The build number must match a currently-pending Jenkins input step.

### Setting up the IMAP watcher

```bash
# Install the systemd service on the Raspberry Pi
sudo cp scripts/pixelpod-imap-watcher.service /etc/systemd/system/

# Edit the service file to match your home directory path
sudo nano /etc/systemd/system/pixelpod-imap-watcher.service

# Enable and start
sudo systemctl daemon-reload
sudo systemctl enable --now pixelpod-imap-watcher

# Check status
sudo systemctl status pixelpod-imap-watcher
journalctl -u pixelpod-imap-watcher -f
```

The service reads credentials from `server/.env` automatically.

### Approval timeout

The Jenkins input step waits **24 hours** before timing out. After timeout, the build is marked as `ABORTED` and no production deploy happens.

---

## 18. Environment Variables Reference

All variables go in `server/.env` (copied from `server/.env.example`).

### Required

| Variable | Description |
|---|---|
| `JWT_SECRET` | 32-byte hex secret for JWT signing. Generate: `python3 -c "import secrets; print(secrets.token_hex(32))"` |
| `ADMIN_USERNAME` | Login username (default: `admin`) |
| `ADMIN_PASSWORD_HASH` | Argon2 hash of your password. Generate: `uv run python3 -c "from argon2 import PasswordHasher; print(PasswordHasher().hash('yourpassword'))"` |

### Spotify

| Variable | Description |
|---|---|
| `SPOTIFY_CLIENT_ID` | From [Spotify Developer Dashboard](https://developer.spotify.com/dashboard) |
| `SPOTIFY_CLIENT_SECRET` | From Spotify Developer Dashboard |
| `SPOTIFY_REDIRECT_URI` | Must match your app's settings: `http://<pi-ip>:8000/auth/spotify/callback` |
| `SPOTIFY_USERNAME` | (optional) Spotify Premium username for fingerprint reference audio |
| `SPOTIFY_PASSWORD` | (optional) Spotify Premium password |

### Storage

| Variable | Default | Description |
|---|---|---|
| `MUSIC_DIR` | `~/Music/PixelPod` | Host path to your music library |
| `IPOD_MEDIA_ROOT` | `/media` | Host path where iPods are mounted (`/run/media` on some distros) |

### Downloads

| Variable | Default | Description |
|---|---|---|
| `MAX_CONCURRENT_DOWNLOADS` | `5` | Parallel yt-dlp download slots |
| `YTDLP_COOKIES_PATH` | `/data/youtube_cookies.txt` | YouTube Music cookies for Premium access |

### CI/CD & Notifications

| Variable | Description |
|---|---|
| `ZOHO_USER` | Zoho email address used as SMTP sender |
| `ZOHO_PASSWORD` | Zoho app password (not account password) |
| `NOTIFY_EMAIL` | Where to send build notifications (also the trusted sender for codephrase approval) |
| `STAGING_URL` | Full URL to staging Flutter Web, e.g. `https://staging.pixelpod.yourdomain.com:8011` |
| `SERVER_URL_STAGING` | Staging API URL baked into Flutter Web build, e.g. `http://192.168.1.10:8010` |
| `SERVER_URL_PROD` | Production API URL for APK build, e.g. `http://192.168.1.10:8000` |
| `WEB_STAGING_DIR` | Host path for Flutter Web files, default `/var/pixelpod/web-staging` |
| `JENKINS_URL` | Jenkins base URL, default `http://localhost:8080` |
| `JENKINS_USER` | Jenkins username for API calls |
| `JENKINS_TOKEN` | Jenkins API token (not password) |
| `JENKINS_JOB` | Jenkins job name, default `pixelpod` |
| `DEPLOY_CODEPHRASE` | Email reply keyword, default `DEPLOY PROD` |
| `POLL_INTERVAL` | IMAP check interval in seconds, default `60` |

---

## 19. API Reference

The full interactive API is available at `http://your-server:8000/docs` (Swagger UI) when the server is running.

### Quick reference

| Method | Path | Description |
|---|---|---|
| `POST` | `/auth/login` | Get JWT token |
| `GET` | `/auth/me` | Verify token |
| `GET` | `/auth/status` | Spotify + YouTube connection status |
| `GET` | `/library` | All tracks (sort, limit, offset) |
| `GET` | `/library/search?q=` | Search tracks |
| `POST` | `/library/refresh` | Re-scan music directory |
| `GET` | `/library/track/{id}/stream` | Stream audio (byte-range) |
| `GET` | `/library/track/{id}/art` | Album art image |
| `POST` | `/library/upload` | Upload audio file |
| `PATCH` | `/library/track/{id}` | Edit metadata |
| `DELETE` | `/library/track/{id}` | Delete track |
| `POST` | `/library/retag` | Start metadata enrichment |
| `GET` | `/library/retag/status` | Retag progress |
| `GET` | `/playlists` | All playlists |
| `POST` | `/playlists` | Create playlist |
| `PUT` | `/playlists/{id}` | Update playlist |
| `DELETE` | `/playlists/{id}` | Delete playlist |
| `GET` | `/sync/status` | iPod connection + sync state |
| `POST` | `/sync/start` | Start iPod sync |
| `POST` | `/sync/cancel` | Cancel sync |
| `POST` | `/import/playlist` | Import playlist from URL |
| `GET` | `/import/queue` | Download queue state |
| `POST` | `/import/review/{job}/{item}` | Accept/reject track |
| `GET` | `/system/storage` | Disk + library stats |
| `GET` | `/dashboard` | Health check |
