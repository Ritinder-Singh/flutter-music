# PixelPod — Claude Context

## Project Purpose

PixelPod is a cross-platform iPod companion app. The core value prop is **bridging classic iPod hardware with modern music management workflows** — replacing outdated iTunes/Finder sync with a self-hosted, network-based alternative.

This is a portfolio/personal project. It will be highlighted on a resume and GitHub, so code quality and architecture decisions should reflect that.

## Monorepo Structure

```
flutter/    — Flutter/Dart app (Android, iOS, macOS, Windows, Linux, Web)
server/     — Python FastAPI backend (runs on Raspberry Pi via Docker)
swift/      — Native SwiftUI iPhone app (iOS 17+)
test/       — pytest server tests + Flutter widget tests
```

## Architecture

- **Flutter app (`flutter/`):** Dart — targets 6 platforms from one codebase
- **Backend (`server/`):** Python FastAPI — self-hosted Raspberry Pi cluster via Docker
- **Swift app (`swift/`):** Native SwiftUI — second first-class iOS client
- **Communication:** HTTP over local network between clients and backend

## Key Files

| Path | Purpose |
|---|---|
| `flutter/lib/main.dart` | Flutter app entry point |
| `flutter/pubspec.yaml` | Flutter dependencies |
| `server/main.py` | FastAPI app, lifespan, router registration |
| `server/routes/library.py` | Library CRUD + upload/delete/patch endpoints |
| `server/services/scanner.py` | Audio file scanner, ISRC extraction |
| `server/models/track.py` | Track + TrackUpdate models |
| `swift/PixelPod.xcodeproj` | Xcode project (iOS 17+, free Apple Dev account) |
| `swift/SETUP.md` | Xcode signing + deploy instructions |

## Backend Stack

- FastAPI + uvicorn
- mutagen — audio tag read/write (easy=True)
- aiofiles — async file streaming for uploads
- spotipy — Spotify Web API + OAuth
- yt-dlp — YouTube Music downloads
- pyacoustid / fpcalc — Chromaprint fingerprinting
- APScheduler — nightly linked-playlist auto-sync
- Docker (target deploy)

## Resume / Positioning

> "Built a cross-platform iPod companion app in Flutter targeting 6 platforms from a single codebase, bridging classic iPod hardware with modern music management workflows. Developed a Python FastAPI backend on a self-hosted Raspberry Pi cluster using Docker for local audio library management and sync."

Keep this framing in mind when making architectural decisions — choices should be defensible and interesting to a recruiter/technical interviewer.
