# May~be

A cross-platform music aggregator that unifies streaming from Spotify, YouTube Music, and Apple Music through user-authenticated OAuth 2.0 flows. The app acts as a client-side aggregator: metadata and audio streams are fetched directly from source platforms using the user's own authenticated session, eliminating middleman API injection and preserving the user's native subscription quality.

## Features

- **Unified Library** - Access playlists, saved tracks, albums, and artists from all connected services in one place
- **High-Fidelity Audio** - Automatic quality selection (up to lossless) based on your subscription tier
- **Adaptive Theming** - UI colors dynamically adapt to the currently playing track's album art and mood
- **Offline Playback** - Download tracks for offline listening with smart storage management
- **Gapless Playback** - Seamless transitions between tracks with crossfade support
- **Privacy-First** - No ads, no tracking, no data sales. Tokens stored locally in OS Keychain/Keystore
- **Voluntary Monetization** - Support via Patreon/GitHub Sponsors or cosmetic purchases

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────────┐
│                         Platforms (Third Party)                   │
│  ┌─────────────┐  ┌─────────────────┐  ┌───────────────────────┐ │
│  │   Spotify   │  │ YouTube Music   │  │   Apple Music         │ │
│  │   Web API   │  │   Internal API  │  │   MusicKit JS         │ │
│  └──────┬──────┘  └────────┬────────┘  └───────────┬───────────┘ │
│         │                  │                       │              │
│         └──────────────────┼───────────────────────┘              │
│                            │  OAuth 2.0 PKCE / MusicKit JWT       │
└────────────────────────────┼──────────────────────────────────────┘
                             │
                             ▼
┌──────────────────────────────────────────────────────────────────┐
│                      May~be Application                      │
│  ┌──────────────┐  ┌──────────────┐  ┌────────────────────────┐  │
│  │ Auth Module  │  │ Audio Engine │  │ Adaptive Theme Engine  │  │
│  │ • PKCE flows │  │ • just_audio │  │ • Color extraction     │  │
│  │ • Token Vault│  │ • ExoPlayer  │  │ • Mood detection       │  │
│  │ • Refresh    │  │ • AVAudio    │  │ • Dynamic palettes     │  │
│  └──────┬───────┘  └──────┬──────┘  └──────────┬─────────────┘  │
│         │                 │                     │                │
│  ┌──────┴─────────────────┴─────────────────────┴─────────────┐  │
│  │                   Platform Adapters                         │  │
│  │   (SpotifyAdapter | YTMAdapter | AppleMusicAdapter)         │  │
│  └─────────────────────────────────────────────────────────────┘  │
│  ┌─────────────────────────────────────────────────────────────┐  │
│  │                  Offline Manager                            │  │
│  │   • Download queue (3 concurrent)                           │  │
│  │   • Isar metadata DB                                        │  │
│  │   • Storage optimizer (LRU eviction)                        │  │
│  └─────────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────┘
```

## Tech Stack

### Frontend (Flutter)
- **Framework**: Flutter 3.24+ / Dart 3.5+
- **State Management**: Riverpod 2.5
- **Navigation**: GoRouter 14
- **Audio**: just_audio + audio_service
- **Authentication**: flutter_appauth (OAuth 2.0 PKCE)
- **Storage**: flutter_secure_storage + Isar (local DB)
- **Networking**: Dio + pretty_dio_logger
- **Theming**: material_color_utilities
- **Background**: workmanager + flutter_background_service

### Backend (Rust)
- **Framework**: Axum 0.8 on Tokio
- **Database**: PostgreSQL + SQLx (migrations embedded, run at startup)
- **Auth**: WebAuthn/Passkey sign-up, HS256 app tokens (jsonwebtoken)
- **Rate Limiting**: tower_governor (100 requests/minute per IP)
- **Webhooks**: Patreon, GitHub Sponsors, Open Collective
- **Group Speaker**: in-memory session hub + WebSocket clock sync

### App core (Rust)
- **Crate**: `rust/` (`maybe_core`), called from Dart through flutter_rust_bridge 2.13, built per platform by cargokit (`rust_builder/`)
- **What runs there**: Spotify, YouTube Music and Apple Music clients (reqwest + Tokio, per-endpoint rate limiting), metadata normalisation, mood detection, album-art colour extraction and mood blending, stream quality choice
- **What stays in Dart**: the UI, audio playback plugins, token storage (secure storage), Isar offline storage, and the web build (no native library there, so it keeps the Dart implementations, which are also the fallback if the library fails to load)
- **Regenerate bindings** after changing `rust/src/api`: `cargo install flutter_rust_bridge_codegen --version 2.13.0` once, then `flutter_rust_bridge_codegen generate`

### Platform-Specific Audio
- **iOS**: AVAudioEngine + AVAudioPlayerNode + 10-band parametric EQ
- **Android**: ExoPlayer (Media3) with crossfade
- **Web**: Web Audio API (AudioContext + AnalyserNode)

## Getting Started

### Prerequisites
- Flutter SDK 3.24.0+
- Dart 3.5.0+
- Xcode 15+ (for iOS)
- Android Studio (for Android)
- Rust (stable, via rustup) for the app core and the backend
- PostgreSQL 16+

### Installation

1. **Clone the repository**
```bash
git clone https://github.com/yourusername/soundbridge.git
cd soundbridge
```

2. **Install Flutter dependencies**
```bash
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
```

3. **Configure platform credentials**
Edit `lib/shared/constants/platforms.dart` with your API credentials:
- Spotify: [Developer Dashboard](https://developer.spotify.com/dashboard)
- YouTube Music: [Google Cloud Console](https://console.cloud.google.com)
- Apple Music: [Apple Developer](https://developer.apple.com)

4. **Configure backend**
```bash
cd backend
cp .env.example .env
# Edit .env with your database URL and secrets
cargo run            # applies migrations, then listens on :3000
cargo test           # set TEST_DATABASE_URL to also run the API tests
```

5. **Run the app**
```bash
# Development
flutter run --flavor development

# Staging
flutter run --flavor staging --dart-define=FLUTTER_ENV=staging

# Production
flutter run --flavor production --dart-define=FLUTTER_ENV=production
```

## Project Structure

```
soundbridge/
├── lib/
│   ├── core/
│   │   ├── auth/           # OAuth 2.0 PKCE, Token Vault
│   │   ├── audio/          # Audio engine, quality selector, platform implementations
│   │   ├── platform/       # Platform adapters (Spotify, YTM, Apple Music)
│   │   ├── theme/          # Adaptive theming, color extraction, mood detection
│   │   └── storage/        # Isar schema, DownloadManager, background tasks
│   ├── features/
│   │   ├── home/           # Home screen
│   │   ├── library/        # Unified library view
│   │   ├── search/         # Cross-platform search
│   │   ├── player/         # Now playing screen with visualizer
│   │   └── settings/       # Account management, quality, storage, supporter
│   ├── shared/
│   │   ├── models/         # Unified data models
│   │   ├── constants/      # Platform configs, app config
│   │   ├── providers/      # Riverpod providers
│   │   ├── router/         # GoRouter configuration
│   │   └── utils/          # Result types, logger
│   └── main.dart
│   └── src/rust/           # flutter_rust_bridge bindings (generated)
├── rust/                   # Rust app core (service clients, metadata, mood, colours)
│   └── src/{api,core,clients}
├── rust_builder/           # cargokit plugin that builds rust/ for each platform
├── backend/                # Rust (Axum + SQLx) API
│   ├── src/
│   │   ├── routes/         # auth, oauth, supporter, webhooks, analytics
│   │   └── group/          # Group Speaker hub, protocol, WebSocket
│   ├── migrations/         # SQL schema (sqlx)
│   └── tests/              # API tests against Postgres
├── android/                # Android configuration
├── ios/                    # iOS configuration
└── .github/workflows/      # CI/CD pipelines
```

## Key Implementation Details

### Authentication Flow
1. App generates PKCE code_verifier and code_challenge
2. Opens platform authorization URL in system browser
3. User authenticates and grants permissions
4. Platform redirects to `soundbridge://callback/{platform}` with auth code
5. App exchanges code + code_verifier for tokens
5. Tokens stored encrypted in OS Keychain/Keystore

### Stream Quality Selection
```
LOSSLESS (1411 kbps, FLAC/ALAC) → Premium only
VERY_HIGH (320 kbps, MP3/AAC/MP4) → Premium default
HIGH (256 kbps, AAC) → Free tier max
MEDIUM (128 kbps, AAC/MP3) → Fallback
```

### Adaptive Theming Pipeline
1. Fetch album art → decode to bitmap
2. Quantize colors (16-level) → find dominant colors
3. Generate palette: primary, secondary, accent, background, surface
4. Detect mood from audio features (energy, valence, tempo, acousticness)
5. Blend palette with mood preset → dynamic ThemeData

### Offline Architecture
- Isar local database with indexed collections
- Download queue with 3 concurrent downloads
- 10GB storage limit with LRU eviction by play count
- Background sync via Workmanager

## CI/CD Pipeline

The project uses GitHub Actions for continuous integration and deployment:

1. **Analyze** - Format check, static analysis, tests
2. **Build Android** - APK + AAB with obfuscation
3. **Build iOS** - Xcode build with TestFlight upload
4. **Build Web** - Flutter web with CanvasKit renderer
5. **Backend** - Rust (Axum + SQLx): fmt, clippy, tests against Postgres
6. **Rust Core** - fmt, clippy, tests for the shared `rust/` crate
7. **Deploy** - Staging (develop branch) / Production (main branch)

## Monetization

May~be is completely free and ad-free. Revenue comes from voluntary support:

| Tier | Price | Benefits |
|------|-------|----------|
| Free | $0 | Basic streaming, 10GB offline, adaptive theming |
| Supporter | $3/mo | 50GB storage, exclusive themes, beta access, badge |
| Patron | $10/mo | Unlimited storage, custom themes, early access, credits |

Payments via Patreon, GitHub Sponsors, or Open Collective webhooks.

## Security

- **No token exfiltration** - Tokens never leave device
- **Certificate pinning** - Platform CDN certificates pinned
- **No embedded secrets** - Client IDs are public OAuth clients
- **Encrypted storage** - Isar DB + flutter_secure_storage (AES-256)
- **No PII logging** - Analytics are anonymized
- **Code obfuscation** - `--obfuscate --split-debug-info` for releases

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Acknowledgments

- [just_audio](https://github.com/ryanheise/just_audio) for audio playback
- [audio_service](https://github.com/ryanheise/audio_service) for background audio
- [flutter_appauth](https://github.com/MaikuB/flutter_appauth) for OAuth
- [Isar](https://isar.dev/) for local database
- [Riverpod](https://riverpod.dev/) for state management
- [GoRouter](https://github.com/flutter/packages/tree/main/packages/go_router) for navigation