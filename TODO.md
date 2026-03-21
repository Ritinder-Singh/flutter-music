# PixelPod — TODO & Roadmap

> Last updated: 2026-03-22
> See `FEATURE_MAP.md` for detailed implementation status. See `GUIDE.md` for setup instructions.

---

## Completed Phases

| Phase | Description | Status |
|---|---|---|
| P0 | Fix blockers, Flask → FastAPI migration | ✅ |
| P1 | Backend core: library CRUD, scanner, streaming, playlists | ✅ |
| P2 | Flutter app: all screens, API client, Riverpod providers, routing | ✅ |
| P3 | Audio playback: just_audio, background service, lock screen controls | ✅ |
| P4 | iPod sync: Rockbox-native file copy, M3U playlists | ✅ |
| P5 | Polish: dark theme, responsive layout, onboarding, TrackArt widget | ✅ |
| P6 | Music import: Spotify/YouTube/Apple Music, Chromaprint verification, linked playlists | ✅ |
| P7 | Metadata enrichment: MusicBrainz + Cover Art Archive retagger | ✅ |
| P8 | JWT auth: login screen, Argon2 + JWT, Dio interceptor, rate limiting | ✅ |
| P9 | CI/CD: Jenkins + Podman + registry, staging/prod envs, email notifications, IMAP deploy approval | ✅ |
| P10 | Swift native app: iOS 17+, all screens, AVFoundation playback | ✅ |

---

## Upcoming / Nice to Have

### High priority

- [ ] **iOS `.ipa` build in CI** — requires macOS. Options:
  - Codemagic free tier (500 min/month) triggered via Jenkins API after staging deploy
  - Mac Mini Jenkins agent node on the local network
- [ ] **Swift app: login screen** — add JWT auth to match the backend; store token in iOS Keychain

### Medium priority

- [ ] **HTTPS for staging** — Add Caddy container to `docker-compose.staging.yml` for automatic Let's Encrypt cert on `staging.pixelpod.yourdomain.com`
- [ ] **GitHub webhook** — Replace 5-minute Jenkins SCM poll with a GitHub webhook for instant pipeline triggers
- [ ] **Token refresh** — Add `POST /auth/refresh` endpoint + Flutter auto-refresh before 24h expiry
- [ ] **Production approval Slack/webhook alternative** — Besides email-codephrase, add a simple webhook URL to approve (for Telegram/Discord/Slack bots)

### Low priority

- [ ] **Prometheus `/metrics` endpoint** for PixelPod API — integrate with existing Grafana stack
- [ ] **SQLite for playlists** — current JSON file storage works for personal use; migrate for libraries >10k tracks
- [ ] **Album + Artist views** in Flutter — grouped browsing beyond the flat track list
- [ ] **Offline mode** — Cache track list in SQLite locally so the app works when server is unreachable
- [ ] **Multi-user auth** — Currently single admin user; add user table to support household sharing

---

## Known Issues

| Issue | Impact | Notes |
|---|---|---|
| `test_storage_no_ipod` fails when iPod is physically connected | Low — test-env only | Mock patches `services.ipod.find_ipod` but route may call it via a different reference |
| `test_load_queue_marks_in_flight_as_failed` — items stay `pending` | Low | `load_queue()` recovery path marks downloading items as `pending` instead of `failed`; needs investigation in `services/importer.py` |
| `just_audio` on web needs CORS + `Accept-Ranges` for seek | Medium | Currently streaming works but scrubbing on Flutter Web may fail without range support |
| Album art 404 for tracks with no embedded art | Low | Flutter `errorBuilder` falls back to `TrackArt` placeholder; UX acceptable |
| Library cache is in-memory only | Low | Server restart clears cache; first request after restart re-scans (acceptable for self-hosted) |

---

## How to Run (Quick Reference)

### Backend

```bash
cd server
uv sync && uv run uvicorn main:app --reload     # dev
podman-compose up -d                             # production
podman-compose -f docker-compose.staging.yml up -d  # staging
```

### Flutter

```bash
cd flutter
make run-dev          # run against localhost
make apk-prod         # release APK for production (edit config/production.json first)
make web-staging      # Flutter Web for staging (edit config/staging.json first)
make test             # unit + widget tests
make analyze          # static analysis
```

### Swift

```bash
open swift/PixelPod.xcodeproj   # then ⌘R in Xcode
```

### Tests

```bash
# Python
cd server && uv run pytest ../test/server/ -v --cov=. --cov-report=html

# Flutter
cd flutter && flutter test test/unit/ test/widget/
cd flutter && flutter test --update-goldens test/screenshots/   # regenerate UI PNGs
```
