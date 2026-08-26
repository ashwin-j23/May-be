# May~be — Complete Technical Implementation Plan

## 1. Executive Summary

This document provides a comprehensive, end-to-end technical implementation for May~be, a cross-platform music aggregator SPA built with Flutter. It covers the complete system architecture, data pipelines, automated workflows, database schema, backend logic, and frontend implementation required for a production-ready system.

**Current State:** 35% production-ready  
**Target State:** 100% production-ready  
**Estimated Effort:** 12-16 weeks with 2-3 engineers

---

## 2. System Architecture Blueprint

### 2.1 High-Level Architecture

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

### 2.2 Technology Stack

| Layer | Technology | Version | Purpose |
|-------|-----------|---------|---------|
| **Frontend** | Flutter | 3.24+ | Cross-platform UI |
| **Language** | Dart | 3.5+ | Application logic |
| **State Management** | Riverpod | 2.6+ | Reactive state |
| **Navigation** | GoRouter | 14.8+ | Client-side routing |
| **Audio** | just_audio + audio_service | 0.9.46 / 0.18.19 | Playback engine |
| **Auth** | flutter_appauth | 12.0.2 | OAuth 2.0 PKCE |
| **Storage** | flutter_secure_storage + Isar | 9.2.4 / 3.1.0+1 | Secure tokens + local DB |
| **Networking** | Dio | 5.11+ | HTTP client |
| **Backend** | Fastify + TypeScript | 4.x / 5.x | API server |
| **Database** | PostgreSQL + Prisma | 16+ / 5.x | Data persistence |
| **CI/CD** | GitHub Actions | - | Automation |

---

## 3. Data Pipelines

### 3.1 Authentication Pipeline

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

**Implementation:**
```dart
// lib/core/auth/spotify_auth.dart
Future<AuthResult> authenticate() async {
  // 1. Generate PKCE verifier
  final verifier = _generateRandomString(128);
  final challenge = base64Url.encode(sha256.convert(utf8.encode(verifier)).bytes);

  // 2. Open authorization URL
  final authUrl = Uri.https('accounts.spotify.com', '/authorize', {
    'client_id': AppConfig.spotifyClientId,
    'response_type': 'code',
    'redirect_uri': AppConfig.spotifyRedirectUri,
    'code_challenge_method': 'S256',
    'code_challenge': challenge,
    'scope': 'user-read-private user-read-email user-library-read user-top-read',
  });

  // 3. Open system browser
  final result = await FlutterWebAuth.authenticate(
    url: authUrl.toString(),
    callbackUrlScheme: 'maybe',
  );

  // 4. Extract auth code
  final code = Uri.parse(result).queryParameters['code'];

  // 5. Exchange code + verifier for tokens
  final tokens = await _exchangeCodeForTokens(code!, verifier);

  // 6. Store in vault
  await _vault.saveTokens('spotify', tokens);

  return AuthResult(success: true, tokens: tokens);
}
```

### 3.2 Library Fetch Pipeline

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

**Implementation:**
```dart
// lib/shared/providers/platform_providers.dart
final librarySummaryProvider = FutureProvider<LibrarySummary>((ref) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  final summary = await spotify.fetchLibrarySummary();

  // Cache in Isar
  final isar = await ref.watch(isarProvider.future);
  await isar.writeTxn(() async {
    await isar.librarySummaries.put(summary.toIsarModel());
  });

  return summary;
});
```

### 3.3 Audio Playback Pipeline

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

**Implementation:**
```dart
// lib/core/audio/audio_handler.dart
Future<void> playTrack(UnifiedTrack track) async {
  // 1. Get stream URL from adapter
  final adapter = PlatformAdapterFactory.getAdapter(track.platform);
  final streamConfig = await adapter.getStreamUrl(track, AudioQuality.veryHigh);

  // 2. Create audio source
  final audioSource = AudioSource.uri(
    Uri.parse(streamConfig.url),
    tag: MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artists.map((a) => a.name).join(', '),
      album: track.album.title,
      artUri: Uri.parse(track.album.coverUrl),
    ),
  );

  // 3. Play
  await _player.setAudioSource(audioSource);
  await _player.play();
}
```

### 3.4 Offline Download Pipeline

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

## 4. Database Schema

### 4.1 Local Database (Isar)

```dart
// lib/core/storage/offline_schema.dart
part 'offline_schema.g.dart';

@collection
class DownloadedTrack {
  Id id;

  @Index()
  late String trackId;

  @Index()
  late String platform;

  late String title;
  late String artist;
  late String album;
  late String coverUrl;
  late String filePath;
  late int fileSizeBytes;
  late int durationMs;
  late AudioQuality quality;
  late DateTime downloadedAt;
  late DateTime lastPlayedAt;
  int playCount = 0;
}

@collection
class OfflinePlaylist {
  Id id;

  @Index()
  late String playlistId;

  late String name;
  late String coverUrl;
  late List<Id> trackIds;
}

@collection
class QueuedChange {
  Id id;

  @Index()
  late String changeId;

  late ChangeType type;
  late String entityType;
  late String entityId;
  late String payloadJson;
  late DateTime createdAt;
  late int retryCount;
  ChangeStatus status = ChangeStatus.pending;
}

@collection
class LibrarySummary {
  Id id;

  @Index()
  late String platform;

  late int totalTracks;
  late int totalAlbums;
  late int totalArtists;
  late int totalPlaylists;
  late DateTime fetchedAt;
}

@collection
class AppSetting {
  Id id;

  @Index()
  late String key;

  late String value;
  late DateTime updatedAt;
}

enum ChangeType { create, update, delete, add, remove }
enum ChangeStatus { pending, syncing, completed, failed }
```

### 4.2 Backend Database (PostgreSQL + Prisma)

```prisma
// backend/prisma/schema.prisma
generator client {
  provider = "prisma-client-js"
}

datasource db {
  provider = "postgresql"
  url      = env("DATABASE_URL")
}

model AppUser {
  id            String   @id @default(cuid())
  username      String   @unique
  email         String?  @unique
  passkeyCredential String? @db.Text
  createdAt     DateTime @default(now())
  updatedAt     DateTime @updatedAt
  supporter     SupporterStatus?
  donations     DonationEvent[]
  analytics     AnalyticsEvent[]

  @@map("app_users")
}

model SupporterStatus {
  id        String   @id @default(cuid())
  userId    String   @unique
  user      AppUser  @relation(fields: [userId], references: [id], onDelete: Cascade)
  tier      String   @default("free") // free | supporter | patron
  active    Boolean  @default(false)
  expiresAt DateTime?
  benefits  String[] // JSON array of benefit keys
  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@map("supporter_statuses")
}

model DonationEvent {
  id          String   @id @default(cuid())
  userId      String
  user        AppUser  @relation(fields: [userId], references: [id], onDelete: Cascade)
  amountCents Int
  currency    String   @default("USD")
  provider    String   // patreon | github | opencollective
  eventType   String   // subscription_created | subscription_cancelled | donation
  metadata    String?  @db.Text
  createdAt   DateTime @default(now())

  @@map("donation_events")
}

model AnalyticsEvent {
  id        String   @id @default(cuid())
  eventName String
  properties String? // JSON
  userId    String?
  sessionId String?
  timestamp DateTime @default(now())

  @@map("analytics_events")
  @@index([eventName])
  @@index([userId])
  @@index([timestamp])
}
```

---

## 5. Backend Implementation

### 5.1 Complete Route Structure

```
backend/src/
├── index.ts                 # Server entry point
├── routes/
│   ├── auth.ts              # Passkey authentication
│   ├── supporter.ts         # Supporter status & webhooks
│   ├── webhooks.ts          # Payment webhooks
│   ├── analytics.ts         # Analytics proxy
│   ├── library.ts           # Library metadata proxy
│   ├── search.ts            # Cross-platform search
│   └── stream.ts            # Stream URL proxy
├── utils/
│   ├── jwt.ts               # JWT signing/verification
│   ├── passkey.ts           # WebAuthn verification
│   └── cache.ts             # In-memory cache
└── middleware/
    ├── auth.ts              # JWT verification
    └── rate-limit.ts        # Rate limiting
```

### 5.2 JWT Implementation (Secure)

```typescript
// backend/src/utils/jwt.ts
import * as jose from 'jose';

const JWT_SECRET = new TextEncoder().encode(process.env.JWT_SECRET!);

export async function generateAppToken(userId: string): Promise<string> {
  return new jose.SignJWT({ userId })
    .setProtectedHeader({ alg: 'HS256' })
    .setIssuedAt()
    .setExpirationTime('7d')
    .sign(JWT_SECRET);
}

export async function verifyAppToken(token: string): Promise<jose.JWTVerifyResult> {
  try {
    const { payload } = await jose.jwtVerify(token, JWT_SECRET, {
      algorithms: ['HS256'],
    });
    return payload as jose.JWTVerifyResult;
  } catch (error) {
    throw new Error('Invalid token');
  }
}
```

### 5.3 Passkey Implementation

```typescript
// backend/src/utils/passkey.ts
import {
  verifyAuthenticationResponse,
  verifyRegistrationResponse,
} from '@simplewebauthn/server';

export async function verifyPasskeyRegistration(
  credential: any,
  expectedChallenge: string,
): Promise<boolean> {
  const verification = await verifyRegistrationResponse({
    credential,
    expectedChallenge,
    expectedOrigin: process.env.EXPECTED_ORIGIN,
    expectedRPID: process.env.EXPECTED_RPID,
  });

  return verification.verified;
}

export async function verifyPasskeyAuthentication(
  credential: any,
  expectedChallenge: string,
): Promise<boolean> {
  const verification = await verifyAuthenticationResponse({
    credential,
    expectedChallenge,
    expectedOrigin: process.env.EXPECTED_ORIGIN,
    expectedRPID: process.env.EXPECTED_RPID,
  });

  return verification.verified;
}
```

### 5.4 Backend Route Implementation

```typescript
// backend/src/routes/library.ts
import { FastifyPluginAsync } from 'fastify';
import { verifyAppToken } from '../utils/jwt.js';

export const libraryRoutes: FastifyPluginAsync = async (fastify) => {
  // Get library summary
  fastify.get('/library/summary', {
    preHandler: [fastify.authenticate],
  }, async (request, reply) => {
    const userId = (request as any).user.userId;

    // In production, this would aggregate from cached platform data
    // For now, return placeholder
    return {
      totalTracks: 0,
      totalAlbums: 0,
      totalArtists: 0,
      totalPlaylists: 0,
      byPlatform: {},
    };
  });

  // Get playlists
  fastify.get('/library/playlists', {
    preHandler: [fastify.authenticate],
  }, async (request, reply) => {
    const { platform, limit = 50, offset = 0 } = request.query as any;

    // Proxy to appropriate platform adapter
    // Implementation depends on cached platform credentials
    return [];
  });

  // Get tracks
  fastify.get('/library/tracks', {
    preHandler: [fastify.authenticate],
  }, async (request, reply) => {
    const { platform, limit = 50, offset = 0 } = request.query as any;
    return [];
  });
};
```

---

## 6. Frontend Implementation

### 6.1 Complete Widget Tree

```
main.dart
└── ProviderScope
    └── MayBeApp
        └── MaterialApp.router
            └── GoRouter
                ├── ShellRoute (MainShell)
                │   ├── / (HomeScreen)
                │   │   ├── AppBar
                │   │   └── RefreshIndicator
                │   │       └── SingleChildScrollView
                │   │           ├── WelcomeSection
                │   │           ├── StatsCards (AsyncBuilder)
                │   │           ├── RecentlyPlayed
                │   │           └── PlaylistsList (AsyncBuilder)
                │   │
                │   ├── /library (LibraryScreen)
                │   │   ├── AppBar
                │   │   ├── TabBar (Tracks/Albums/Artists/Playlists)
                │   │   └── TabBarView
                │   │       ├── TracksList
                │   │       ├── AlbumsGrid
                │   │       ├── ArtistsList
                │   │       └── PlaylistsList
                │   │
                │   ├── /search (SearchScreen)
                │   │   ├── SearchBar
                │   │   ├── PlatformFilterChips
                │   │   ├── SuggestionsList
                │   │   └── SearchResultsList
                │   │
                │   └── /settings (SettingsScreen)
                │       ├── AccountCard
                │       ├── ConnectedServicesCard
                │       ├── PlaybackQualityCard
                │       ├── NotificationsCard
                │       ├── PrivacyCard
                │       └── AboutCard
                │
                └── /player/:trackId (PlayerScreen)
                    ├── AlbumArt (with color extraction)
                    ├── TrackInfo
                    ├── ProgressBar
                    ├── PlaybackControls
                    ├── QueueButton
                    └── BottomSheet (QueueSheet)
```

### 6.2 Key Provider Architecture

```dart
// lib/shared/providers/shared_providers.dart
final isarProvider = FutureProvider<Isar>((ref) async {
  final dir = await getApplicationDocumentsDirectory();
  return await Isar.open(
    [DownloadedTrackSchema, OfflinePlaylistSchema, QueuedChangeSchema, LibrarySummarySchema, AppSettingSchema],
    directory: dir.path,
  );
});

final tokenVaultProvider = Provider<TokenVault>((ref) {
  return TokenVault(const FlutterSecureStorage());
});

final spotifyAdapterProvider = Provider<SpotifyAdapter>((ref) {
  return SpotifyAdapter(ref.watch(tokenVaultProvider));
});

final librarySummaryProvider = FutureProvider<LibrarySummary>((ref) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.fetchLibrarySummary();
});

final playlistsProvider = FutureProvider.family<List<UnifiedPlaylist>, int>((ref, offset) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.fetchPlaylists(offset: offset);
});

final searchResultsProvider = FutureProvider.family<List<UnifiedTrack>, String>((ref, query) async {
  if (query.isEmpty) return [];
  
  final adapters = PlatformAdapterFactory.getAllAdapters();
  final results = <UnifiedTrack>[];

  for (final adapter in adapters) {
    try {
      final tracks = await adapter.search(query);
      results.addAll(tracks);
    } catch (e) {
      // Log but continue
    }
  }

  return results;
});
```

### 6.3 Critical Bug Fixes

#### Fix 1: Duplicate tokenVaultProvider

```dart
// lib/shared/providers/platform_providers.dart
// REMOVE this duplicate:
// final tokenVaultProvider = Provider<TokenVault>((ref) {
//   return TokenVault(const FlutterSecureStorage());
// });

// INSTEAD, import from token_vault.dart:
import '../../core/auth/token_vault.dart';
```

#### Fix 2: Double AudioHandler Initialization

```dart
// lib/core/audio/audio_factory.dart
class AudioFactory {
  static SoundBridgeAudioHandler? _handler;
  static bool _initialized = false;

  static Future<SoundBridgeAudioHandler> getAudioHandler() async {
    if (_handler != null) return _handler!;

    // Check if AudioService is already running
    if (!_initialized) {
      await initAudioService();
      _initialized = true;
    }

    // Get existing instance from AudioService instead of creating new one
    _handler = AudioService.instance as SoundBridgeAudioHandler? ?? SoundBridgeAudioHandler();
    return _handler!;
  }
}
```

#### Fix 3: Player Progress Bug

```dart
// lib/features/player/player_screen.dart
// WRONG:
// final duration = playbackState?.bufferedPosition ?? Duration.zero;

// CORRECT:
final duration = _audioHandler?.player.duration ?? Duration.zero;
final position = playbackState?.position ?? Duration.zero;
```

#### Fix 4: Library Summary Bug

```dart
// lib/core/platform/spotify_adapter.dart
Future<LibrarySummary> fetchLibrarySummary() async {
  final tokens = await _vault.getTokens('spotify');
  if (tokens == null) throw Exception('Not authenticated');

  await _setAccessToken(tokens.accessToken);

  // Fetch playlists to get total count
  final playlistsResponse = await _dio.get('/me/playlists', queryParameters: {'limit': 1});
  final totalPlaylists = playlistsResponse.data['total'] ?? 0;

  // Fetch tracks to get total count
  final tracksResponse = await _dio.get('/me/tracks', queryParameters: {'limit': 1});
  final totalTracks = tracksResponse.data['total'] ?? 0;

  // Fetch albums
  final albumsResponse = await _dio.get('/me/albums', queryParameters: {'limit': 1});
  final totalAlbums = albumsResponse.data['total'] ?? 0;

  return LibrarySummary(
    platform: Platform.spotify,
    totalTracks: totalTracks,
    totalAlbums: totalAlbums,
    totalArtists: 0,
    totalPlaylists: totalPlaylists,
  );
}
```

---

## 7. Automated Workflows

### 7.1 GitHub Actions CI/CD

```yaml
# .github/workflows/ci.yml
name: CI/CD

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]

jobs:
  analyze:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.24.0'
          channel: 'stable'
      - run: flutter pub get
      - run: flutter analyze

  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.24.0'
      - run: flutter pub get
      - run: flutter test --coverage
      - uses: codecov/codecov-action@v4

  build-android:
    needs: [analyze, test]
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.24.0'
      - uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'
      - run: flutter pub get
      - run: flutter build apk --release
      - uses: actions/upload-artifact@v4
        with:
          name: release-apk
          path: build/app/outputs/flutter-apk/app-release.apk

  build-ios:
    needs: [analyze, test]
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.24.0'
      - run: flutter pub get
      - run: flutter build ios --release --no-codesign
      - uses: actions/upload-artifact@v4
        with:
          name: ios-build
          path: build/ios/iphoneos/Runner.app

  build-web:
    needs: [analyze, test]
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.24.0'
      - run: flutter pub get
      - run: flutter build web --release
      - uses: actions/upload-artifact@v4
        with:
          name: web-build
          path: build/web/

  backend:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: '20'
      - run: cd backend && npm install
      - run: cd backend && npm run prisma:generate
      - run: cd backend && npm run lint
      - run: cd backend && npm run test
```

### 7.2 Pre-commit Hooks

```yaml
# .pre-commit-config.yaml
repos:
  - repo: local
    hooks:
      - id: flutter-analyze
        name: Flutter Analyze
        entry: flutter analyze
        language: system
        pass_filenames: []
      - id: flutter-format
        name: Flutter Format
        entry: dart format .
        language: system
        pass_filenames: []
      - id: flutter-test
        name: Flutter Test
        entry: flutter test
        language: system
        pass_filenames: []
```

---

## 8. Security Specifications

### 8.1 Threat Model

| Threat | Mitigation | Implementation |
|--------|-----------|----------------|
| Token theft | Tokens in OS Keychain/Keystore | `flutter_secure_storage` with platform encryption |
| MITM attacks | TLS 1.3 + certificate pinning | Dio `CertificatePinningHttpClientAdapter` |
| Reverse engineering | Dart obfuscation + ProGuard | `--obfuscate --split-debug-info` + ProGuard rules |
| Data leakage | No PII logging, encrypted DB | Anonymized analytics, Isar encryption |
| Backend compromise | Backend never handles user tokens | Client-side only token management |

### 8.2 OAuth Security

- **PKCE only** — No client secrets in the app
- **Short-lived tokens** — Access tokens expire in ~1 hour
- **Secure storage** — `flutter_secure_storage` with platform encryption
- **Biometric lock** — Optional local auth via `local_auth`

---

## 9. UI/UX Design Principles

### 9.1 Design System

```dart
// lib/shared/theme/app_theme.dart
class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
      ),
      fontFamily: 'Inter',
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      cardTheme: CardTheme(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
```

### 9.2 Adaptive Theming

```dart
// lib/core/theme/adaptive_theme_provider.dart
class AdaptiveThemeNotifier extends ChangeNotifier {
  ThemeData _currentTheme = ThemeData.light();
  Color _primaryColor = Colors.blue;

  Future<void> applyTrackTheme(UnifiedTrack track) async {
    // Extract colors from album art
    final palette = await AlbumColorExtractor.extractFromUrl(track.album.coverUrl);
    
    // Detect mood from audio features
    final mood = MoodDetector.detect(track);
    final moodConfig = MoodThemeConfig.presets[mood]!;

    _primaryColor = palette.primary;

    _currentTheme = ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: palette.primary,
        brightness: palette.background.computeLuminance() > 0.5
            ? Brightness.light
            : Brightness.dark,
      ),
      scaffoldBackgroundColor: palette.background,
      cardTheme: CardTheme(
        color: palette.surface,
        elevation: 4,
      ),
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _FadeTransitionBuilder(moodConfig.animationSpeed),
          TargetPlatform.iOS: _FadeTransitionBuilder(moodConfig.animationSpeed),
        },
      ),
    );

    notifyListeners();
  }
}
```

---

## 10. Deployment Architecture

### 10.1 Production Deployment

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

### 10.2 Local Development Environment

```bash
# Terminal 1: PostgreSQL
sudo systemctl start postgresql

# Terminal 2: Backend
cd backend
npm install
cp .env.example .env
npm run prisma:generate
npm run prisma:migrate
npm run dev
# → http://localhost:3000

# Terminal 3: Flutter
cd /home/aj/Ashwin200423/project/May~be
flutter pub get
flutter run -d <device-id>
```

---

## 11. Implementation Checklist

### Phase 1: Critical Fixes (Week 1-2)

- [ ] Fix duplicate `tokenVaultProvider`
- [ ] Fix double AudioHandler initialization
- [ ] Fix player progress calculation
- [ ] Add iOS callback URL scheme
- [ ] Fix Spotify stream URL
- [ ] Fix library summary total count
- [ ] Fix backend JWT implementation
- [ ] Add iOS URL scheme to Info.plist

### Phase 2: Core Audio & Platform (Week 3-5)

- [ ] Implement Spotify streaming (backend proxy or SDK)
- [ ] Implement YouTube Music OAuth
- [ ] Implement Apple Music MusicKit
- [ ] Fix GaplessPlayer crossfade
- [ ] Implement Web Audio API
- [ ] Remove or integrate PrefetchBuffer
- [ ] Connect platform audio channels

### Phase 3: Backend & Data (Week 6-8)

- [ ] Implement backend search/stream/library endpoints
- [ ] Fix passkey verification with @simplewebauthn/server
- [ ] Add payment integration
- [ ] Add analytics tracking in Flutter
- [ ] Implement background audio tasks
- [ ] Add notification system

### Phase 4: Polish & Production (Week 9-12)

- [ ] Add CI/CD pipeline
- [ ] Implement certificate pinning
- [ ] Add crash reporting (Sentry)
- [ ] Write comprehensive tests
- [ ] Add Proguard rules
- [ ] Persist settings state
- [ ] Add accessibility labels
- [ ] Responsive design for tablets

---

## 12. Conclusion

This implementation plan provides a complete roadmap to transform May~be from its current 35% production-ready state to a fully functional, production-ready cross-platform music aggregator. The architecture is sound, the codebase is well-structured, and the remaining work is primarily focused on fixing critical bugs, implementing missing platform integrations, and hardening the backend security.

**Estimated timeline to production:** 12-16 weeks with 2-3 engineers  
**Estimated timeline to MVP:** 4-6 weeks (after Phase 1 + Phase 2 core)
