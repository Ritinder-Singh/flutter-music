# PixelPod — Modern Companion App for iPod

A cross-platform companion app that bridges classic iPod hardware with modern music management workflows. Manage your local audio library, build playlists, sync tracks to your iPod, and import music from Spotify, YouTube Music, and Apple Music — all from a Flutter app or native SwiftUI iPhone app, backed by a self-hosted FastAPI server.

---

## What It Does

iPods are great for offline listening, but their native management software is outdated and platform-locked. PixelPod fills that gap with a modern, self-hosted alternative:

- **Library management** — Browse, search, upload, and organize your local audio collection
- **Playlist management** — Create and edit playlists synced to your iPod
- **Music import** — Import playlists from Spotify, YouTube Music, and Apple Music with Chromaprint fingerprint verification
- **iPod sync** — Sync tracks and playlists directly to a connected iPod
- **Audio playback** — Stream from your library with background playback and lock screen controls
- **Self-hosted backend** — FastAPI server runs on your own hardware (Raspberry Pi, NAS, etc.) so your music never leaves your network

---

## Architecture

```
Flutter App (6 platforms)          Swift iPhone App
         │                                │
         │        HTTP (local network)    │
         └──────────────┬─────────────────┘
                        ▼
           Python FastAPI Backend
             Raspberry Pi / Docker
                        │
                        ▼
             Local Audio Library
```

**Flutter frontend (`flutter/`):** Single Dart codebase targeting Android, iOS, Windows, macOS, Linux, and Web

**Swift app (`swift/`):** Native SwiftUI iPhone app — second first-class iOS client, iOS 17+

**Backend (`server/`):** Python FastAPI — local audio library management, music import pipeline, iPod sync — deployed via Docker on a Raspberry Pi cluster

---

## Tech Stack

| Layer | Technology |
|---|---|
| Flutter frontend | Flutter / Dart, Riverpod, go_router, just_audio |
| Swift frontend | SwiftUI, @Observable, Swift Testing, AVFoundation |
| Backend | Python, FastAPI, mutagen, yt-dlp, spotipy, APScheduler |
| Fingerprinting | Chromaprint / fpcalc, pyacoustid |
| Deployment | Docker, Raspberry Pi |

---

## Getting Started

### Prerequisites

- Flutter SDK `^3.10.0`
- Python 3.11+ with [uv](https://docs.astral.sh/uv/)
- Docker (for backend deployment on Pi)
- Xcode 15+ (Swift app, macOS only)

### Run the Flutter app

```bash
cd flutter
flutter pub get
flutter run -d macos   # or android / ios / chrome
```

### Run the backend server (local dev)

```bash
cd server
uv sync
.venv/bin/uvicorn main:app --reload
# API docs: http://localhost:8000/docs
```

### Run the backend server (Docker / Raspberry Pi)

```bash
cd server
MUSIC_DIR=/path/to/music docker compose up
```

### Build and run the Swift app

Open `swift/PixelPod.xcodeproj` in Xcode, select your device, and press `⌘R`. See `swift/SETUP.md` for signing instructions.

---

## Platforms

| Platform | Client |
|---|---|
| Android | Flutter |
| iOS | Flutter + Swift |
| macOS | Flutter |
| Windows | Flutter |
| Linux | Flutter |
| Web | Flutter |

---

## Project Status

Fully implemented across all phases: library management, audio playback, iPod sync, music import pipeline (Spotify / YouTube Music / Apple Music), and a native Swift iPhone app. Backend runs on a self-hosted Raspberry Pi via Docker.
