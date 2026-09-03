# May~be — System Architecture

## 1. Executive Summary

**May~be** is a cross-platform music aggregator that unifies streaming from Spotify, YouTube Music, and Apple Music through user-authenticated OAuth 2.0 flows. It is architected as a single-page application (SPA) using Flutter, with a minimal optional backend for app-level authentication and supporter features.

### Key Characteristics
- **Single codebase** targeting Android, iOS, Web, Linux, macOS, and Windows
- **Client-side aggregator** — streams are fetched directly from platform CDNs using the user's own authenticated session
- **Privacy-first** — no token exfiltration, no tracking, no ads
- **Offline-first** — local Isar database with download manager
- **Adaptive UI** — album art color extraction + mood-based theming

---

## 2. System Context

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                            External Music Platforms                            │
│  ┌──────────────┐  ┌──────────────────────┐  ┌─────────────────────────────┐ │
│  │   Spotify    │  │   YouTube Music      │  │   Apple Music               │ │
│  │   Web API    │  │   Internal API       │  │   MusicKit JS               │ │
│  │  (Open)      │  │   (Proprietary)      │  │   (Hybrid)                  │ │
│  └──────┬───────┘  └──────────┬───────────┘  └───────────┬─────────────────┘ │
│         │                     │                          │                    │
│         └─────────────────────┼──────────────────────────┘                    │
│                               │  OAuth 2.0 PKCE / MusicKit JWT              │
└───────────────────────────────┼──────────────────────────────────────────────┘
                                │
                                ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│                           May~be Application                                  │
│                                                                                │
│  ┌─────────────────┐  ┌─────────────────┐  ┌──────────────────────────────┐  │
│  │   Auth Module   │  │  Audio Engine   │  │   Adaptive Theme Engine      │  │
│  │  • PKCE flows   │  │  • just_audio   │  │   • Color extraction         │  │
│  │  • Token Vault  │  │  • ExoPlayer    │  │   • Mood detection           │  │
│  │  • Refresh      │  │  • AVAudio      │  │   • Dynamic palettes         │  │
│  └────────┬────────┘  └────────┬────────┘  └──────────────┬───────────────┘  │
│           │                   │                           │                   │
│  ┌────────┴───────────────────┴───────────────────────────┴───────────────┐  │
│  │                      Platform Adapter Layer                              │  │
│  │   SpotifyAdapter  │  YTMAdapter  │  AppleMusicAdapter                  │  │
│  │   (Web API)       │  (Internal)  │  (MusicKit/OAuth)                    │  │
│  └──────────────────────────────┬──────────────────────────────────────────┘  │
│                                 │                                              │
│  ┌──────────────────────────────┴──────────────────────────────────────────┐  │
│  │                        Offline Manager                                   │  │
│  │   • Download queue (3 concurrent)                                        │  │
│  │   • Isar metadata DB                                                     │  │
│  │   • Storage optimizer (LRU eviction)                                      │  │
│  └──────────────────────────────────────────────────────────────────────────┘  │
│                                                                                │
│  ┌──────────────────────────────────────────────────────────────────────────┐ │
│  │                     Optional Backend (Fastify)                            │ │
│  │   • Passkey auth  • Supporter webhooks  • Analytics proxy                 │ │
│  │   • NEVER touches user tokens or audio streams                            │ │
│  └──────────────────────────────────────────────────────────────────────────┘ │
└──────────────────────────────────────────────────────────────────────────────┘
```

---

## 3. Architecture Layers

### 3.1 Presentation Layer

| Component | Technology | Responsibility |
|-----------|-----------|----------------|
| **Framework** | Flutter 3.24+ / Dart 3.5+ | Cross-platform UI rendering |
| **State Management** | Riverpod 2.6+ | Dependency injection, reactive state |
| **Navigation** | GoRouter 14.8+ | Declarative routing, deep linking |
| **Theming** | Material 3 + Dynamic Color | Adaptive themes from album art |

**Key Screens:**
- `SplashScreen` — Branding, initialization
- `HomeScreen` — Unified dashboard with stats, recent plays, playlists
- `LibraryScreen` — Tracks, albums, artists, playlists tabs
- `SearchScreen` — Cross-platform search with suggestions
- `PlayerScreen` — Now playing with queue, lyrics, visualizer
- `SettingsScreen` — Account, connected services, quality, downloads

### 3.2 Domain Layer

| Module | Responsibility |
|--------|---------------|
| **Auth** | OAuth 2.0 PKCE, token vault, biometric auth |
| **Platform** | Adapters for Spotify, YTM, Apple Music |
| **Audio** | Playback engine, quality selector, gapless playback |
| **Storage** | Isar DB, download manager, background tasks |
| **Theme** | Color extraction, mood detection, adaptive theming |

### 3.3 Data Layer

| Component | Technology | Responsibility |
|-----------|-----------|---------------|
| **Local DB** | Isar 3.1+ | Offline metadata, downloads, queue |
| **Secure Storage** | flutter_secure_storage | Token vault, secrets |
| **Networking** | Dio 5.11+ | HTTP client with interceptors |
| **Caching** | Custom CacheManager | In-memory + disk cache |

### 3.4 Platform Layer

| Platform | Runtime | Audio Backend | OAuth Method |
|----------|---------|---------------|--------------|
| **Android** | Flutter Engine + Kotlin | ExoPlayer (Media3) | flutter_appauth + Custom Tabs |
| **iOS** | Flutter Engine + Swift | AVAudioEngine | ASWebAuthenticationSession |
| **Web** | Flutter Web + JS | HTML5 Audio / Web Audio API | System browser popup |
| **Linux** | Flutter Desktop + C++ | GStreamer via platform channel | Local HTTP server |
| **macOS** | Flutter Desktop + Swift | AVFoundation | Custom URL scheme |
| **Windows** | Flutter Desktop + C++ | WASAPI | Local HTTP server |

---

## 4. Data Flow Architecture

### 4.1 Authentication Flow

```
┌─────────────┐     ┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│   Flutter   │     │   System    │     │   Platform  │     │   Token     │
│    App      │────▶│   Browser   │────▶│   OAuth     │────▶│   Vault     │
│             │     │             │     │   Endpoint  │     │   (Secure)  │
└─────────────┘     └─────────────┘     └─────────────┘     └─────────────┘
       │                                                         │
       │  1. Generate PKCE verifier                               │
       │  2. Open auth URL                                        │
       │  3. User authenticates                                   │
       │  4. Receive auth code                                    │
       │  5. Exchange code + verifier                             │
       │  6. Store tokens encrypted                               │
       └─────────────────────────────────────────────────────────┘
```

### 4.2 Library Fetch Flow

```
┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│   Home      │    │  Platform   │    │   Normal-   │    │   Isar      │
│  Screen     │───▶│  Adapter    │───▶│   izer      │───▶│   Cache     │
│             │    │             │    │             │    │             │
└─────────────┘    └─────────────┘    └─────────────┘    └─────────────┘
       │                  │                   │                  │
       │  1. Request      │  2. Fetch raw    │  3. Transform    │  4. Store
       │     library      │     JSON from    │     to unified   │     locally
       │                  │     Spotify API  │     models       │
       │◀─────────────────┼─────────────────┼──────────────────┘
       │  5. Render       │
       └──────────────────┘
```

### 4.3 Audio Playback Flow

```
┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│   Player    │    │   Quality   │    │   Platform  │    │   Audio     │
│  Screen     │───▶│  Selector   │───▶│   Adapter   │───▶│   Engine    │
│             │    │             │    │             │    │             │
└─────────────┘    └─────────────┘    └─────────────┘    └─────────────┘
       │                  │                   │                  │
       │  1. User plays   │  2. Select best  │  3. Resolve      │  4. Play
       │     track        │     quality      │     stream URL   │     stream
       │                  │                  │                  │
       │◀─────────────────┼──────────────────┼──────────────────┘
       │  5. Update UI    │
       └──────────────────┘
```

### 4.4 Offline Download Flow

```
┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│   User      │    │   Download  │    │   Platform  │    │   Local     │
│  Action     │───▶│  Manager    │───▶│   Adapter   │───▶│   Storage   │
│             │    │             │    │             │    │             │
└─────────────┘    └─────────────┘    └─────────────┘    └─────────────┘
       │                  │                   │                  │
       │  1. Tap          │  2. Enqueue       │  3. Get stream    │  4. Save
       │     download     │     task          │     URL           │     file
       │                  │                   │                  │
       │◀─────────────────┼──────────────────┼──────────────────┘
       │  5. Update       │
       │     progress     │
       └──────────────────┘
```

---

## 5. Unified Data Model

```dart
enum Platform { spotify, youtubeMusic, appleMusic }

enum AudioQuality { lossless, veryHigh, high, medium }
enum AudioFormat { mp3, aac, mp4, flac, alac }

class UnifiedTrack {
  final String id;           // Internal UUID
  final String sourceId;     // Platform-specific ID
  final Platform platform;
  final String title;
  final List<UnifiedArtist> artists;
  final UnifiedAlbum album;
  final int duration;        // Milliseconds
  final List<String> genre;
  final List<MoodTag> mood;
  final ColorPalette? colorPalette;
  final int bitrate;
  final AudioFormat format;
  final String? streamUrl;
  final int playCount;
  final DateTime lastPlayed;
  final bool isLocal;
  final AudioFeatures? audioFeatures;
}

class UnifiedAlbum {
  final String id;
  final String sourceId;
  final Platform platform;
  final String title;
  final String coverUrl;
  final DateTime releaseDate;
  final List<UnifiedTrack> tracks;
}

class UnifiedArtist {
  final String id;
  final String sourceId;
  final Platform platform;
  final String name;
  final String? imageUrl;
  final List<String> genres;
}

class UnifiedPlaylist {
  final String id;
  final String sourceId;
  final Platform platform;
  final String name;
  final String? coverUrl;
  final List<UnifiedTrack> tracks;
  final bool isOwned;
}

class StreamConfig {
  final String url;
  final int bitrate;
  final AudioFormat format;
  final DateTime expiresAt;
  final List<StreamOption> streams;
}

class TokenSet {
  final String accessToken;
  final String? refreshToken;
  final DateTime expiresAt;
}

class AudioFeatures {
  final double energy;
  final double valence;
  final double tempo;
  final double acousticness;
  final double danceability;
  final double instrumentalness;
}

class ColorPalette {
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color background;
  final Color surface;
}

class LibrarySummary {
  final int totalTracks;
  final int totalAlbums;
  final int totalArtists;
  final int totalPlaylists;
  final Map<Platform, int> byPlatform;
}
```

---

## 6. Security Architecture

### 6.1 Threat Model

| Threat | Mitigation |
|--------|-----------|
| Token theft | Tokens stored in OS Keychain/Keystore only |
| MITM attacks | TLS 1.3 + certificate pinning for platform APIs |
| Reverse engineering | Dart obfuscation + ProGuard/R8 |
| Data leakage | No PII logging, encrypted local DB |
| Backend compromise | Backend never handles user tokens or audio streams |

### 6.2 Authentication Security

- **PKCE only** — No client secrets in the app
- **Short-lived tokens** — Access tokens expire in ~1 hour
- **Secure storage** — `flutter_secure_storage` with platform encryption
- **Biometric lock** — Optional local auth via `local_auth`

### 6.3 Network Security

```dart
class SecureDioClient {
  late final Dio _dio;

  void initialize() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConfig.current.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
    ));

    // Certificate pinning
    _dio.httpClientAdapter = CertificatePinningHttpClientAdapter(
      pinnedCertificateHashes: [
        'sha256/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
      ],
    );

    // Request/response logging (dev only)
    if (kDebugMode) {
      _dio.interceptors.add(PrettyDioLogger());
    }
  }
}
```

---

## 7. Backend Architecture

### 7.1 Backend Scope

The backend is **minimal and optional**. It handles only app-level features:

| Service | Purpose | Data Handled |
|---------|---------|--------------|
| **Passkey Auth** | App features login | Username only |
| **Supporter Status** | Verify donations | Tier, expiry |
| **Webhooks** | Patreon/GitHub/OC | Donation events |
| **Analytics Proxy** | PostHog aggregation | Anonymized events |

**The backend NEVER handles:**
- User music tokens
- Audio streams
- Listening history
- Personal data

### 7.2 API Design

```
┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│   Flutter   │────▶│   Fastify   │────▶│  PostgreSQL │
│     App     │     │   Server    │     │   + Prisma  │
└─────────────┘     └─────────────┘     └─────────────┘
       │                     │
       │  REST/JSON          │  Prisma ORM
       │  JWT auth           │  Migrations
       │  Rate limiting      │  Connection pool
       └─────────────────────┘
```

### 7.3 Deployment Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                    Production Deployment                       │
│                                                                │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐       │
│  │   Vercel    │    │   Railway   │    │   Cloudflare│       │
│  │   (Web)     │    │   (Backend) │    │   (CDN)     │       │
│  └─────────────┘    └─────────────┘    └─────────────┘       │
│                                                                │
│  ┌─────────────────────────────────────────────────────┐      │
│  │              GitHub Actions CI/CD                      │      │
│  │  • Android APK/AAB  • iOS TestFlight  • Web deploy     │      │
│  └─────────────────────────────────────────────────────┘      │
└──────────────────────────────────────────────────────────────┘
```

---

## 8. Local Environment Deployment

### 8.1 Prerequisites

```bash
# Required versions
Flutter SDK: 3.24.0+
Dart SDK: 3.5.0+
JDK: 17 (for Android builds)
Android SDK: API 36
Node.js: 20+ (for backend)
PostgreSQL: 16+ (for backend)
```

### 8.2 Environment Setup

```bash
# 1. Clone repository
git clone https://github.com/ashwin-j23/May~be.git
cd May~be

# 2. Install Flutter dependencies
flutter pub get

# 3. Configure JDK 17
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk
flutter config --jdk-dir=$JAVA_HOME

# 4. Configure Android SDK
export ANDROID_HOME=/home/aj/Android/Sdk
export PATH=$PATH:$ANDROID_HOME/platform-tools

# 5. Install backend dependencies
cd backend
npm install
cp .env.example .env
cd ..
```

### 8.3 Local Build Commands

```bash
# Android APK (release)
flutter build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols

# Android App Bundle
flutter build appbundle --release

# iOS (requires macOS + Xcode)
flutter build ios --release

# Web
flutter build web --release

# Linux
flutter build linux --release

# macOS
flutter build macos --release

# Windows
flutter build windows --release
```

### 8.4 Local Run Commands

```bash
# Run on connected Android device
flutter run -d <device-id>

# Run on iOS simulator (macOS only)
flutter run -d <simulator-id>

# Run on Chrome
flutter run -d chrome

# Run on Linux desktop
flutter run -d linux

# Run in debug mode
flutter run --debug

# Run with flavor
flutter run --flavor development --dart-define=FLUTTER_ENV=development
```

### 8.5 Backend Local Setup

```bash
# 1. Navigate to backend
cd backend

# 2. Install dependencies
npm install

# 3. Configure environment
cp .env.example .env
# Edit .env with your DATABASE_URL, JWT_SECRET, etc.

# 4. Generate Prisma client
npm run prisma:generate

# 5. Run database migrations
npm run prisma:migrate

# 6. Start development server
npm run dev

# Backend runs at http://localhost:3000
```

### 8.6 ADB Installation Commands

```bash
# Check connected devices
adb devices

# Install APK
adb install -r build/app/outputs/flutter-apk/app-release.apk

# Uninstall
adb uninstall com.maybe.app

# Launch app
adb shell monkey -p com.maybe.app -c android.intent.category.LAUNCHER 1

# View logs
adb logcat -s flutter | grep "com.maybe.app"
```

---

## 9. Configuration Management

### 9.1 Environment Variables

```dart
// lib/shared/constants/app_config.dart
class AppConfig {
  static const String appName = 'May~be';
  static const String packageName = 'com.maybe.app';
  static const int versionCode = 1;
  static const String versionName = '1.0.0';

  // API endpoints
  static const String spotifyClientId = 'YOUR_SPOTIFY_CLIENT_ID';
  static const String youtubeClientId = 'YOUR_YOUTUBE_CLIENT_ID';
  static const String appleTeamId = 'YOUR_APPLE_TEAM_ID';
  static const String appleKeyId = 'YOUR_APPLE_KEY_ID';

  // Backend
  static const String backendUrl = 'http://localhost:3000';
  static const String apiVersion = 'v1';

  // Features
  static const bool enableAnalytics = false;
  static const bool enableCrashReporting = false;
  static const int maxConcurrentDownloads = 3;
  static const int maxOfflineStorageGB = 10;
}
```

### 9.2 Build Flavors

| Flavor | Purpose | API Endpoint | Analytics |
|--------|---------|--------------|-----------|
| `development` | Local dev | `http://localhost:3000` | Disabled |
| `staging` | QA testing | `https://staging-api.maybe.app` | Enabled |
| `production` | Live release | `https://api.maybe.app` | Enabled |

### 9.3 Platform-Specific Configuration

#### Android (`android/app/build.gradle.kts`)
```kotlin
android {
    namespace = "com.maybe.app"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    defaultConfig {
        applicationId = "com.maybe.app"
        minSdk = 21
        targetSdk = 36
        versionCode = 1
        versionName = "1.0.0"
        manifestPlaceholders["appAuthRedirectScheme"] = "maybe"
    }
}
```

#### iOS (`ios/Runner/Info.plist`)
```xml
<key>CFBundleIdentifier</key>
<string>com.maybe.app</string>
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleURLSchemes</key>
        <array>
            <string>maybe</string>
        </array>
    </dict>
</array>
```

---

## 10. Monitoring & Observability

### 10.1 Logging Strategy

| Level | Usage | Destination |
|-------|-------|-------------|
| `DEBUG` | Development diagnostics | Console only |
| `INFO` | Notable events | Console + file (dev) |
| `WARNING` | Recoverable issues | Crashlytics (prod) |
| `ERROR` | Failures | Crashlytics + console |

### 10.2 Performance Metrics

- **Cold start time**: < 2 seconds
- **Screen transition**: < 300ms
- **Audio playback start**: < 500ms
- **API response time**: < 1 second
- **Offline search**: < 100ms

### 10.3 Health Checks

```dart
class HealthCheck {
  static Future<Map<String, bool>> runAll() async {
    return {
      'audio_service': await AudioFactory.isInitialized,
      'isar_database': await IsarProvider.isHealthy,
      'token_vault': await TokenVault.isHealthy,
      'network': await DioHelper.isConnected,
      'storage': await StorageHelper.hasSpace,
    };
  }
}
```

---

## 11. Scalability Considerations

| Concern | Current Solution | Future Scaling |
|---------|------------------|----------------|
| Large libraries | Pagination + lazy loading | Infinite scroll with caching |
| Stream URL expiry | Background refresh | Proactive token rotation |
| Audio buffering | 2MB prefetch buffer | Adaptive bitrate streaming |
| Color extraction | Isolate + compute() | WebAssembly for web |
| Offline search | Isar FTS | IndexedDB for web |
| Multi-platform | Flutter shared code | Platform channels for native features |

---

## 12. Technology Stack Summary

| Layer | Technology | Version |
|-------|-----------|---------|
| **Frontend** | Flutter | 3.24+ |
| **Language** | Dart | 3.5+ |
| **State** | Riverpod | 2.6+ |
| **Routing** | GoRouter | 14.8+ |
| **Audio** | just_audio + audio_service | 0.9.46 / 0.18.19 |
| **Auth** | flutter_appauth | 12.0.2 |
| **Storage** | flutter_secure_storage + Isar | 9.2.4 / 3.1.0+1 |
| **Networking** | Dio | 5.11+ |
| **Backend** | Fastify + TypeScript | 4.x / 5.x |
| **Database** | PostgreSQL + Prisma | 16+ / 5.x |
| **CI/CD** | GitHub Actions | - |
| **Deployment** | Vercel (web) + Railway (backend) | - |

---

## 13. Single-Page Application Model

May~be follows the SPA architecture pattern within Flutter:

```
┌─────────────────────────────────────────────────────────────┐
│                    Main Entry Point                           │
│                      main.dart                                │
│                     ProviderScope                            │
└───────────────────────────┬─────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────────┐
│                    GoRouter Shell                             │
│  ┌─────────┐  ┌─────────┐  ┌─────────┐  ┌─────────┐        │
│  │  Home   │  │ Library │  │ Search  │  │Settings │        │
│  │  /      │  │  /lib   │  │  /search│  │  /set   │        │
│  └─────────┘  └─────────┘  └─────────┘  └─────────┘        │
│                                                               │
│  ┌─────────────────────────────────────────────┐             │
│  │           PlayerRoute /player/:id             │             │
│  └─────────────────────────────────────────────┘             │
└─────────────────────────────────────────────────────────────┘
```

**Key SPA characteristics:**
- **Single entry point**: `main.dart` initializes app once
- **Client-side routing**: GoRouter manages all navigation without page reloads
- **Persistent state**: Riverpod providers survive route changes
- **Shell navigation**: Bottom nav persists across tab switches
- **No server-rendered pages**: All UI rendered by Flutter engine

---

## 14. Integration Points

### 14.1 Open-Source Integrations

| Integration | Purpose | License |
|-------------|---------|---------|
| **just_audio** | Audio playback | MIT |
| **audio_service** | Background audio | MIT |
| **flutter_appauth** | OAuth PKCE | MIT |
| **Isar** | Local database | MIT |
| **Riverpod** | State management | MIT |
| **GoRouter** | Navigation | BSD-3 |
| **Dio** | HTTP client | MIT |
| **Logger** | Logging | MIT |

### 14.2 Proprietary Platform Integrations

| Platform | API Type | Auth Method | Rate Limits |
|----------|----------|-------------|-------------|
| **Spotify** | Web API | OAuth 2.0 PKCE | 180 requests/min |
| **YouTube Music** | Internal API | OAuth 2.0 | Undocumented |
| **Apple Music** | MusicKit JS | Developer token + User token | Per-app limits |

### 14.3 Backend Integrations

| Service | Purpose | Protocol |
|---------|---------|----------|
| **Patreon** | Supporter webhooks | HTTPS POST |
| **GitHub Sponsors** | Supporter webhooks | HTTPS POST |
| **Open Collective** | Supporter webhooks | HTTPS POST |
| **PostHog** | Analytics | HTTPS API |

---

## 15. Disaster Recovery & Backup

### 15.1 Data Backup Strategy

```dart
class BackupManager {
  static Future<void> exportData() async {
    final isar = await IsarProvider.instance;
    final tracks = await isar.downloadedTracks.where().findAll();
    final playlists = await isar.offlinePlaylists.where().findAll();

    final backup = {
      'tracks': tracks.map((t) => t.toJson()).toList(),
      'playlists': playlists.map((p) => p.toJson()).toList(),
      'exportedAt': DateTime.now().toIso8601String(),
    };

    final file = File('/tmp/maybe_backup.json');
    await file.writeAsString(json.encode(backup));
  }

  static Future<void> importData(String backupPath) async {
    final file = File(backupPath);
    final jsonStr = await file.readAsString();
    final backup = json.decode(jsonStr);

    final isar = await IsarProvider.instance;
    await isar.writeTxn(() async {
      for (final track in backup['tracks']) {
        await isar.downloadedTracks.put(DownloadedTrack.fromJson(track));
      }
      for (final playlist in backup['playlists']) {
        await isar.offlinePlaylists.put(OfflinePlaylist.fromJson(playlist));
      }
    });
  }
}
```

---

## 16. Appendix: Complete File Structure

```
May~be/
├── android/                    # Android platform
│   ├── app/
│   │   ├── build.gradle.kts
│   │   ├── proguard-rules.pro
│   │   └── src/main/
│   │       ├── AndroidManifest.xml
│   │       ├── kotlin/com/maybe/app/
│   │       │   └── MainActivity.kt
│   │       └── res/
│   ├── gradle/
│   └── build.gradle.kts
├── ios/                        # iOS platform
│   └── Runner/
│       ├── Info.plist
│       ├── Runner.entitlements
│       ├── Podfile
│       └── SoundBridge/
│           └── IOSAudioPlayer.swift
├── linux/                      # Linux desktop
├── macos/                      # macOS desktop
├── windows/                    # Windows desktop
├── web/                        # Web platform
├── backend/                    # Fastify backend
│   ├── src/
│   │   ├── index.ts
│   │   ├── routes/
│   │   └── utils/
│   ├── prisma/
│   │   └── schema.prisma
│   ├── package.json
│   └── tsconfig.json
├── lib/                        # Flutter source code
│   ├── main.dart
│   ├── core/
│   │   ├── api/
│   │   ├── audio/
│   │   ├── auth/
│   │   ├── platform/
│   │   ├── storage/
│   │   └── theme/
│   ├── features/
│   │   ├── home/
│   │   ├── library/
│   │   ├── search/
│   │   ├── player/
│   │   ├── settings/
│   │   └── splash/
│   └── shared/
│       ├── constants/
│       ├── models/
│       ├── providers/
│       ├── router/
│       ├── theme/
│       ├── utils/
│       └── widgets/
├── test/                       # Tests
├── assets/                     # Static assets
├── docs/                       # Documentation
├── .github/workflows/          # CI/CD
├── architecture.md             # This document
├── pubspec.yaml
├── build_android.sh
├── build_ios.sh
├── build_web.sh
└── docker-compose.yml          # Backend + DB
```
