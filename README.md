# PixelPod — Modern Companion App for iPod

A cross-platform companion app that bridges classic iPod hardware with modern music management workflows. Manage your local audio library, build playlists, sync tracks to a Rockbox iPod, and import music from Spotify, YouTube Music, and Apple Music — all from a Flutter app or native SwiftUI iPhone app, backed by a self-hosted FastAPI server on a Raspberry Pi.

---

## What It Does

- **Library management** — Browse, search, upload, edit metadata, and organize your local audio collection
- **Music import** — Import playlists from Spotify, YouTube Music, and Apple Music with Chromaprint fingerprint verification
- **Metadata enrichment** — Automatically fix track tags and album art via MusicBrainz + Cover Art Archive
- **Playlist management** — Create and edit playlists synced to your iPod
- **iPod sync (Rockbox)** — Direct file copy to Rockbox iPod filesystem; no iTunes DB required
- **Audio playback** — In-app streaming with background playback and lock screen controls
- **JWT authentication** — Secure login gate for the Flutter Web app
- **Self-hosted backend** — FastAPI server on a Raspberry Pi; your music never leaves your network
- **CI/CD pipeline** — Jenkins on Raspberry Pi with Podman, email notifications, and one-command production deploys

---

## Architecture

```
Flutter App (6 platforms)       Swift iPhone App (iOS 17+)
         │                                │
         │         HTTP (LAN)             │
         └──────────────┬─────────────────┘
                        ▼
           Python FastAPI Backend
         Raspberry Pi — Podman containers
                        │
              ┌─────────┴──────────┐
              ▼                    ▼
       /music (library)    /media (iPod USB)

Jenkins ─── registry.lan:5000 ─── Grafana / Prometheus
```

**Flutter (`flutter/`):** Single Dart codebase — Android, iOS, macOS, Windows, Linux, Web

**Swift (`swift/`):** Native SwiftUI iPhone app — iOS 17+

**Backend (`server/`):** Python FastAPI — library management, import pipeline, Rockbox sync, JWT auth

---

## Tech Stack

| Layer | Technology |
|---|---|
| Flutter frontend | Flutter / Dart, Riverpod, go_router, just_audio, audio_service |
| Swift frontend | SwiftUI, @Observable, AVFoundation |
| Backend | Python, FastAPI, mutagen, yt-dlp, spotipy, APScheduler |
| Auth | JWT (python-jose) + Argon2 password hashing + slowapi rate limiting |
| Fingerprinting | Chromaprint / fpcalc, pyacoustid |
| Deployment | Podman, Raspberry Pi, Jenkins CI/CD |

---

## Quick Start

### 1. Run the backend

```bash
cd server
cp .env.example .env       # fill in credentials — see GUIDE.md §18
uv sync
uv run uvicorn main:app --reload
# API docs: http://localhost:8000/docs
```

### 2. Run the Flutter app (development)

```bash
cd flutter
flutter pub get
make run-dev               # or: flutter run --dart-define-from-file=config/development.json
```

### 3. Build for production

Edit `flutter/config/production.json` with your Raspberry Pi's IP, then:

```bash
# Android APK
cd flutter && make apk-prod

# Flutter Web
cd flutter && make web-prod

# Staging APK / Web
cd flutter && make apk-staging
cd flutter && make web-staging
```

### 4. Deploy server on Raspberry Pi

```bash
cd server
# Production
podman-compose up -d --build

# Staging (separate containers on different ports)
podman-compose -f docker-compose.staging.yml up -d

# Or use the deploy script:
./scripts/deploy-pixelpod.sh staging    # or: production, all
```

### 5. Swift app (iOS)

```bash
open swift/PixelPod.xcodeproj
# See swift/SETUP.md for signing instructions
```

---

## Platforms

| Platform | Client |
|---|---|
| Android | Flutter |
| iOS | Flutter + Swift |
| macOS | Flutter |
| Windows | Flutter |
| Linux | Flutter |
| Web | Flutter (JWT login required) |

---

## Environments

| Environment | API Port | Web Port | Image Tag |
|---|---|---|---|
| Production | 8000 | — | `:latest` |
| Staging | 8010 | 8011 | `:staging` |

---

## Documentation

| File | Purpose |
|---|---|
| `GUIDE.md` | Complete setup and usage guide — start here |
| `FEATURE_MAP.md` | Detailed implementation status for every endpoint, screen, and service |
| `TODO.md` | Development roadmap and known issues |
| `CLAUDE.md` | Context for AI-assisted development |
| `swift/SETUP.md` | Xcode signing + deploy instructions |

---

## Project Status

Fully implemented: library management, audio playback, Rockbox iPod sync, music import pipeline (Spotify / YouTube Music / Apple Music), metadata enrichment, JWT authentication, native Swift iPhone app, and a complete CI/CD pipeline on Raspberry Pi with Jenkins + Podman.
