# Platform Connector — Technical Architecture & Implementation Plan

## 1. Executive Summary

The **Platform Connector** is a first-class feature in May~be's Settings that allows users to link multiple music streaming services (YouTube Music, Spotify, Apple Music, JioSaavn) to their account. Once connected, the app unifies libraries, playlists, and playback across all services into a single interface.

This document provides:
- OAuth 2.0 workflow for YouTube Music (Google/Gmail)
- Standardized integration pattern for all major platforms
- Backend API design for token management and proxying
- Frontend UI/UX specifications
- Security and privacy architecture
- Firebase testing integration plan

---

## 2. Current State Analysis

| Component | Status | Gap |
|-----------|--------|-----|
| Spotify OAuth PKCE | ✅ Implemented | None |
| YouTube Music Auth | ⚠️ Partial | No OAuth; uses internal API without user auth |
| Apple Music Auth | ⚠️ Partial | Requires manual developer token + MusicKit user token |
| Token Vault | ✅ Implemented | Supports all platforms via `sb_token_<platform>_*` keys |
| Platform Adapters | ✅ Implemented | `PlatformAdapter` interface + factory pattern |
| Connected Services UI | ⚠️ Partial | Spotify works; YTM/Apple show "coming soon" |
| Backend OAuth Proxy | ❌ Missing | No backend endpoints for OAuth flows |
| Firebase Testing | ❌ Missing | No Firebase config or test integration |

---

## 3. Platform Connector Architecture

```
┌──────────────────────────────────────────────────────────────────┐
│                        May~be Application                        │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │                    Platform Connector Layer                 │  │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────────┐  │  │
│  │  │ Auth Services│  │Token Manager │  │Connection State  │  │  │
│  │  │ • OAuth 2.0  │  │• Refresh     │  │• Connected       │  │  │
│  │  │ • PKCE       │  │• Revoke      │  │• Syncing         │  │  │
│  │  │ • Apple Sign │  │• Vault       │  │• Error           │  │  │
│  │  └──────┬───────┘  └──────┬───────┘  └────────┬─────────┘  │  │
│  │         │                 │                     │            │  │
│  │  ┌──────┴─────────────────┴─────────────────────┴─────────┐  │  │
│  │  │              Platform Adapter Factory                   │  │  │
│  │  │  (Spotify | YouTubeMusic | AppleMusic | JioSaavn)      │  │  │
│  │  └────────────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────────┘  │
│                              │                                    │
│                              ▼                                    │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │                  Backend API (Fastify)                      │  │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────────┐  │  │
│  │  │ /oauth/*     │  │ /platforms/* │  │ /sync/*          │  │  │
│  │  │ • callback   │  │ • connect    │  │ • library        │  │  │
│  │  │ • token      │  │ • disconnect │  │ • playlists      │  │  │
│  │  │ • refresh    │  │ • status     │  │ • tracks         │  │  │
│  │  └──────────────┘  └──────────────┘  └──────────────────┘  │  │
│  └────────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────┘
```

---

## 4. YouTube Music OAuth 2.0 Workflow

### 4.1 Authentication Method

YouTube Music does **not** have a public OAuth 2.0 API for consumer accounts. The app uses **Google Sign-In** to authenticate the user's Google/Gmail account, then exchanges the Google ID token for a YouTube Music session token.

**Flow:**
```
User taps "Connect YouTube Music"
    │
    ▼
Google Sign-In (OAuth 2.0 via google_sign_in / flutter_appauth)
    │
    ▼
Receive Google ID Token + Access Token
    │
    ▼
Backend: Exchange Google ID Token for YouTube Music SID cookie
    │  POST /oauth/youtube/token
    │  Body: { google_id_token, google_access_token }
    │
    ▼
Backend: Use SID to call YouTube Music internal API
    │  • Validate token
    │  • Create user session
    │  • Return app-specific JWT
    │
    ▼
Store tokens in TokenVault (sb_token_youtube_music_*)
    │
    ▼
Connect YouTubeMusicAdapter with stored tokens
    │
    ▼
Fetch library, playlists, etc.
```

### 4.2 Implementation Details

#### Frontend: YouTube Music Auth Service

```dart
class YouTubeMusicAuthService {
  static const String _redirectUri = 'maybe://callback/youtube';
  static const String _authEndpoint = 'https://accounts.google.com/o/oauth2/v2/auth';
  static const String _tokenEndpoint = 'https://oauth2.googleapis.com/token';
  static const String _youtubeScope = 'https://www.googleapis.com/auth/youtube.readonly';

  final FlutterAppAuth _appAuth = const FlutterAppAuth();
  final TokenVault _vault;

  YouTubeMusicAuthService(this._vault);

  Future<AuthResult> authenticate() async {
    // 1. Generate PKCE code verifier/challenge
    final codeVerifier = _generateRandomString(128);
    final codeChallenge = await _generateCodeChallenge(codeVerifier);

    // 2. Launch Google OAuth flow
    final result = await _appAuth.authorizeAndExchangeCode(
      AuthorizationTokenRequest(
        AppConfig.current.googleClientId,
        _redirectUri,
        clientSecret: AppConfig.current.googleClientSecret,
        serviceConfiguration: AuthorizationServiceConfiguration(
          authorizationEndpoint: _authEndpoint,
          tokenEndpoint: _tokenEndpoint,
        ),
        scopes: [_youtubeScope, 'openid', 'profile', 'email'],
        codeChallenge: codeChallenge,
        codeChallengeMethod: 'S256',
      ),
    );

    if (result == null || result.accessToken == null) {
      return AuthResult.failure('Google authentication cancelled');
    }

    // 3. Send Google tokens to backend for YouTube Music session creation
    final backendTokens = await _exchangeForYoutubeTokens(
      result.idToken!,
      result.accessToken!,
    );

    // 4. Store in vault
    await _vault.saveTokens('youtube_music', backendTokens);

    return AuthResult.success(backendTokens);
  }

  Future<TokenSet> _exchangeForYoutubeTokens(String idToken, String accessToken) async {
    final response = await dio.post(
      '${AppConfig.current.baseUrl}/oauth/youtube/token',
      data: {
        'google_id_token': idToken,
        'google_access_token': accessToken,
      },
    );

    return TokenSet(
      accessToken: response.data['access_token'],
      refreshToken: response.data['refresh_token'],
      expiresAt: DateTime.now().add(
        Duration(seconds: response.data['expires_in'] ?? 3600),
      ),
    );
  }
}
```

#### Backend: YouTube Music Token Exchange

```typescript
// backend/src/routes/oauth.ts
import { FastifyInstance } from 'fastify';
import { google } from 'googleapis';
import { generateAppToken, verifyAppToken } from '../utils/jwt.js';

export function registerOAuthRoutes(fastify: FastifyInstance) {
  // Exchange Google ID token for YouTube Music session
  fastify.post('/oauth/youtube/token', async (request, reply) => {
    const schema = z.object({
      google_id_token: z.string(),
      google_access_token: z.string(),
    });

    const { google_id_token, google_access_token } = schema.parse(request.body);

    // Verify Google ID token
    const ticket = await google.oauth2.v2.OAuth2Client.verifyIdToken({
      idToken: google_id_token,
      audience: process.env.GOOGLE_CLIENT_ID,
    });

    const payload = ticket.getPayload();
    const googleId = payload?.sub;
    const email = payload?.email;

    if (!googleId) {
      return reply.status(400).send({ error: 'Invalid Google token' });
    }

    // Create or update user
    let user = await prisma.appUser.findFirst({
      where: { email: email },
    });

    if (!user) {
      user = await prisma.appUser.create({
        data: {
          username: email?.split('@')[0] ?? googleId,
          email: email,
          passkeyCredential: null,
        },
      });
    }

    // Generate YouTube Music session tokens
    // In production, use a headless browser or ytmusicapi to create session
    const ytmusicTokens = await createYoutubeMusicSession(google_access_token);

    // Store platform connection
    await prisma.platformConnection.create({
      data: {
        userId: user.id,
        platform: 'YOUTUBE_MUSIC',
        accessToken: ytmusicTokens.access_token,
        refreshToken: ytmusicTokens.refresh_token,
        expiresAt: new Date(Date.now() + 3600 * 1000),
      },
    });

    // Generate app JWT
    const appToken = await generateAppToken(user.id, user.username);

    return {
      access_token: appToken,
      refresh_token: ytmusicTokens.refresh_token,
      expires_in: 3600,
    };
  });

  // Refresh YouTube Music tokens
  fastify.post('/oauth/youtube/refresh', async (request, reply) => {
    // Refresh logic using stored refresh token
  });

  // Disconnect platform
  fastify.post('/oauth/youtube/disconnect', async (request, reply) => {
    // Revoke tokens and delete connection
  });
}
```

---

## 5. Standardized Integration Pattern

### 5.1 Platform Connector Service Interface

```dart
abstract class PlatformConnectorService {
  Platform get platform;
  String get displayName;
  IconData get icon;
  Color get brandColor;

  Future<bool> isConnected();
  Future<void> connect();
  Future<void> disconnect();
  Future<ConnectionStatus> getStatus();
  Future<void> syncLibrary();
}

class ConnectionStatus {
  final bool isConnected;
  final DateTime? connectedAt;
  final DateTime? lastSyncAt;
  final int? libraryCount;
  final String? error;

  const ConnectionStatus({
    required this.isConnected,
    this.connectedAt,
    this.lastSyncAt,
    this.libraryCount,
    this.error,
  });
}
```

### 5.2 Platform-Specific Implementations

#### Spotify Connector

```dart
class SpotifyConnector implements PlatformConnectorService {
  @override
  Platform get platform => Platform.spotify;

  @override
  Future<bool> isConnected() async {
    final tokens = await _vault.getTokens('spotify');
    return tokens != null && !tokens.isExpired;
  }

  @override
  Future<void> connect() async {
    final auth = SpotifyAuthService(_vault, const FlutterSecureStorage());
    final result = await auth.authenticate();
    if (result.isFailure) throw Exception(result.error);
  }

  @override
  Future<void> disconnect() async {
    await _vault.deleteTokens('spotify');
    await SpotifyAuthService(_vault, const FlutterSecureStorage()).logout();
  }
}
```

#### YouTube Music Connector

```dart
class YouTubeMusicConnector implements PlatformConnectorService {
  @override
  Platform get platform => Platform.youtubeMusic;

  @override
  Future<void> connect() async {
    final auth = YouTubeMusicAuthService(_vault);
    final result = await auth.authenticate();
    if (result.isFailure) throw Exception(result.error);

    // Initialize adapter with new tokens
    final adapter = PlatformAdapterFactory.getAdapter(Platform.youtubeMusic);
    await adapter?.initialize();
  }

  @override
  Future<void> disconnect() async {
    await _vault.deleteTokens('youtube_music');
    // Backend: revoke session
    await dio.post('${AppConfig.current.baseUrl}/oauth/youtube/disconnect');
  }
}
```

#### Apple Music Connector

```dart
class AppleMusicConnector implements PlatformConnectorService {
  @override
  Platform get platform => Platform.appleMusic;

  @override
  Future<void> connect() async {
    // 1. Ensure developer token is configured
    if (AppConfig.current.appleDeveloperToken.isEmpty) {
      throw Exception('Apple Music developer token not configured');
    }

    // 2. Show MusicKit JS authorization in WebView
    final userToken = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AppleMusicAuthScreen(
          developerToken: AppConfig.current.appleDeveloperToken,
        ),
      ),
    );

    if (userToken == null) throw Exception('Authorization cancelled');

    // 3. Store user token
    await _vault.saveTokens('apple_music', TokenSet(
      accessToken: userToken,
      expiresAt: DateTime.now().add(const Duration(days: 180)),
    ));
  }
}
```

#### JioSaavn Connector

```dart
class JioSaavnConnector implements PlatformConnectorService {
  @override
  Platform get platform => Platform.jioSaavn;

  @override
  Future<void> connect() async {
    // JioSaavn uses email/password OAuth
    final credentials = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => JioSaavnAuthScreen(),
      ),
    );

    if (credentials == null) throw Exception('Authentication cancelled');

    // Exchange credentials for token via backend
    final response = await dio.post(
      '${AppConfig.current.baseUrl}/oauth/jiosaavn/token',
      data: {
        'email': credentials['email'],
        'password': credentials['password'],
      },
    );

    await _vault.saveTokens('jio_saavn', TokenSet(
      accessToken: response.data['access_token'],
      refreshToken: response.data['refresh_token'],
      expiresAt: DateTime.now().add(Duration(seconds: response.data['expires_in'])),
    ));
  }
}
```

---

## 6. Backend API Design

### 6.1 New Routes

| Method | Endpoint | Purpose |
|--------|----------|---------|
| POST | `/oauth/youtube/token` | Exchange Google tokens for YTM session |
| POST | `/oauth/youtube/refresh` | Refresh YouTube Music tokens |
| POST | `/oauth/youtube/disconnect` | Revoke YouTube Music connection |
| POST | `/oauth/apple/token` | Exchange Apple Music user token |
| POST | `/oauth/apple/disconnect` | Revoke Apple Music connection |
| POST | `/oauth/jiosaavn/token` | Exchange JioSaavn credentials |
| POST | `/oauth/jiosaavn/disconnect` | Revoke JioSaavn connection |
| GET | `/platforms/status` | Get all platform connection statuses |
| POST | `/platforms/connect` | Generic platform connect endpoint |
| POST | `/platforms/disconnect` | Generic platform disconnect endpoint |
| POST | `/sync/library` | Trigger library sync for platform |
| GET | `/sync/status` | Get sync status for all platforms |

### 6.2 Database Schema Updates

```prisma
model PlatformConnection {
  id          String   @id @default(cuid())
  userId      String
  platform    PlatformType
  accessToken String
  refreshToken String?
  expiresAt   DateTime?
  metadata    String?  // JSON for platform-specific data
  connectedAt DateTime @default(now())
  lastSyncAt  DateTime?
  
  user AppUser @relation(fields: [userId], references: [id], onDelete: Cascade)
  
  @@unique([userId, platform])
  @@map("platform_connections")
}

enum PlatformType {
  SPOTIFY
  YOUTUBE_MUSIC
  APPLE_MUSIC
  JIO_SAAVN
}
```

### 6.3 Token Refresh Strategy

```typescript
// backend/src/utils/token_refresh.ts
export async function refreshPlatformToken(
  connection: PlatformConnection,
): Promise<TokenSet> {
  switch (connection.platform) {
    case 'SPOTIFY':
      return refreshSpotifyToken(connection.refreshToken);
    case 'YOUTUBE_MUSIC':
      return refreshYoutubeMusicToken(connection.refreshToken);
    case 'APPLE_MUSIC':
      // Apple Music tokens don't expire, return as-is
      return {
        access_token: connection.accessToken,
        refresh_token: connection.refreshToken,
        expires_in: 86400,
      };
    case 'JIO_SAAVN':
      return refreshJioSaavnToken(connection.refreshToken);
  }
}
```

---

## 7. Frontend UI/UX Design

### 7.1 Connected Services Screen (Enhanced)

```
┌─────────────────────────────────────┐
│  Connected Services            [Done]│
├─────────────────────────────────────┤
│                                     │
│  ┌─────────────────────────────────┐│
│  │ 🟢 Spotify                     ││
│  │ Connected • Synced 2 min ago    ││
│  │                    [Disconnect]  ││
│  └─────────────────────────────────┘│
│                                     │
│  ┌─────────────────────────────────┐│
│  │ 🔴 YouTube Music               ││
│  │ Not connected                   ││
│  │              [Connect]          ││
│  └─────────────────────────────────┘│
│                                     │
│  ┌─────────────────────────────────┐│
│  │ 🍎 Apple Music                 ││
│  │ Connected • Synced 1 hour ago   ││
│  │              [Disconnect]       ││
│  └─────────────────────────────────┘│
│                                     │
│  ┌─────────────────────────────────┐│
│  │ 🎵 JioSaavn                    ││
│  │ Not connected                   ││
│  │              [Connect]          ││
│  └─────────────────────────────────┘│
│                                     │
│  ─────────────────────────────────  │
│                                     │
│  SYNC SETTINGS                      │
│  ┌─────────────────────────────────┐│
│  │ Auto-sync on launch      [ON]   ││
│  │ Background sync          [ON]   ││
│  │ Sync frequency           [1h]   ││
│  └─────────────────────────────────┘│
│                                     │
└─────────────────────────────────────┘
```

### 7.2 OAuth Flow Screens

#### YouTube Music Connect Flow

```
┌─────────────────────────────────────┐
│  Connect YouTube Music              │
├─────────────────────────────────────┤
│                                     │
│  ┌─────────────────────────────────┐│
│  │                                 ││
│  │   [Google Logo]                 ││
│  │                                 ││
│  │  Sign in with your Google       ││
│  │  account to access              ││
│  │  YouTube Music                  ││
│  │                                 ││
│  │  [Continue with Google]         ││
│  │                                 ││
│  │  We'll have access to:          ││
│  │  • View your YouTube Music      ││
│  │    library                      ││
│  │  • Manage your playlists        ││
│  │  • View listening history       ││
│  │                                 ││
│  └─────────────────────────────────┘│
│                                     │
└─────────────────────────────────────┘
```

#### Apple Music Connect Flow

```
┌─────────────────────────────────────┐
│  Connect Apple Music                │
├─────────────────────────────────────┤
│                                     │
│  ┌─────────────────────────────────┐│
│  │                                 ││
│  │   [Apple Logo]                  ││
│  │                                 ││
│  │  Sign in with your Apple ID     ││
│  │  to access Apple Music          ││
│  │                                 ││
│  │  [Sign in with Apple]           ││
│  │                                 ││
│  │  Requires:                      ││
│  │  • iOS 14.0+ / macOS 11.0+      ││
│  │  • Active Apple Music           ││
│  │    subscription                 ││
│  │                                 ││
│  └─────────────────────────────────┘│
│                                     │
└─────────────────────────────────────┘
```

---

## 8. Security & Privacy Architecture

### 8.1 Token Storage

```
TokenVault (FlutterSecureStorage)
├── sb_token_spotify_access
├── sb_token_spotify_refresh
├── sb_token_spotify_expires
├── sb_token_youtube_music_access
├── sb_token_youtube_music_refresh
├── sb_token_youtube_music_expires
├── sb_token_apple_music_access
├── sb_token_apple_music_expires
├── sb_token_jio_saavn_access
├── sb_token_jio_saavn_refresh
└── sb_token_jio_saavn_expires
```

### 8.2 Security Measures

1. **Biometric Lock**: Optional biometric authentication for token access
2. **Token Encryption**: All tokens encrypted at rest via FlutterSecureStorage
3. **Refresh Token Rotation**: Refresh tokens rotated on each use
4. **Token Expiry**: Automatic expiry and cleanup
5. **Revocation**: One-tap disconnect revokes tokens on both client and server
6. **No Token Logging**: Tokens never logged in debug output
7. **HTTPS Only**: All OAuth flows over HTTPS with certificate pinning
8. **Scope Minimization**: Request only minimum required scopes

---

## 9. Firebase Testing Integration

### 9.1 Firebase Configuration

Add to `pubspec.yaml`:
```yaml
dependencies:
  firebase_core: ^3.6.0
  firebase_auth: ^5.3.0
  firebase_crashlytics: ^4.2.0
  firebase_analytics: ^11.3.0
  firebase_app_distribution: ^5.0.0
  firebase_test_flutter: ^1.3.0  # For Test Lab
```

### 9.2 Firebase Test Lab Integration

```yaml
# .github/workflows/firebase_test.yml
name: Firebase Test Lab

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]

jobs:
  test-android:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.24.0'

      - name: Install dependencies
        run: flutter pub get

      - name: Run tests
        run: flutter test

      - name: Build debug APK
        run: flutter build apk --debug

      - name: Upload to Firebase Test Lab
        uses: wzieba/Firebase-Distribution-Github-Action@v1
        with:
          appId: ${{ secrets.FIREBASE_ANDROID_APP_ID }}
          serviceCredentialsFile: firebase_credentials.json
          groups: testers
          releaseNotes: |
            Automated test build

      - name: Run Firebase Test Lab
        run: |
          gcloud firebase test android run \
            --type instrumentation \
            --app build/app/outputs/apk/debug/app-debug.apk \
            --test build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk \
            --device model=Pixel8,version=34,locale=en,orientation=portrait \
            --device model=Pixel7,version=34,locale=en,orientation=portrait \
            --device model=OnePlus12,version=34,locale=en,orientation=portrait \
            --timeout 600s
```

### 9.3 Crashlytics Integration

```dart
// lib/main.dart
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Set up Crashlytics
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterError;

  // Forward uncaught errors to Crashlytics
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  runApp(const ProviderScope(child: MayBeApp()));
}
```

### 9.4 Analytics Events

```dart
// lib/core/analytics/firebase_analytics.dart
class FirebaseAnalyticsService {
  static Future<void> logPlatformConnected(Platform platform) async {
    await FirebaseAnalytics.instance.logEvent(
      name: 'platform_connected',
      parameters: {
        'platform': platform.name,
        'timestamp': DateTime.now().toIso8601String(),
      },
    );
  }

  static Future<void> logPlatformDisconnected(Platform platform) async {
    await FirebaseAnalytics.instance.logEvent(
      name: 'platform_disconnected',
      parameters: {'platform': platform.name},
    );
  }

  static Future<void> logLibrarySync(Platform platform, int count) async {
    await FirebaseAnalytics.instance.logEvent(
      name: 'library_sync',
      parameters: {
        'platform': platform.name,
        'item_count': count,
      },
    );
  }
}
```

---

## 10. Implementation Roadmap

### Phase 1: Foundation (Week 1-2)
- [ ] Create `PlatformConnection` Prisma model + migration
- [ ] Implement backend `/oauth/*` routes
- [ ] Create `PlatformConnectorService` interface
- [ ] Implement `SpotifyConnector` (already has auth)
- [ ] Add Firebase to `pubspec.yaml` and configure `firebase_options.dart`

### Phase 2: YouTube Music (Week 3-4)
- [ ] Implement `YouTubeMusicAuthService` with Google Sign-In
- [ ] Create backend `/oauth/youtube/token` endpoint
- [ ] Implement `YouTubeMusicConnector`
- [ ] Update `ConnectedServicesScreen` for YTM
- [ ] Add Firebase Test Lab for Android
- [ ] Add Crashlytics error reporting

### Phase 3: Apple Music (Week 5-6)
- [ ] Implement `AppleMusicAuthService` with MusicKit JS
- [ ] Create backend `/oauth/apple/token` endpoint
- [ ] Implement `AppleMusicConnector`
- [ ] Update `ConnectedServicesScreen` for Apple Music
- [ ] Test on iOS simulators with Firebase Test Lab

### Phase 4: JioSaavn + Polish (Week 7-8)
- [ ] Implement `JioSaavnConnector`
- [ ] Create backend `/oauth/jiosaavn/token` endpoint
- [ ] Add sync indicators and progress UI
- [ ] Implement background sync via Workmanager
- [ ] Add Firebase Analytics events
- [ ] End-to-end testing on Firebase Test Lab

---

## 11. File Structure

```
lib/
├── core/
│   ├── auth/
│   │   ├── spotify_auth.dart          # Existing
│   │   ├── youtube_music_auth.dart    # NEW
│   │   ├── apple_music_auth.dart      # NEW
│   │   ├── jio_saavn_auth.dart        # NEW
│   │   └── token_vault.dart           # Existing
│   ├── platform/
│   │   ├── platform_adapter.dart      # Existing
│   │   ├── platform_adapter_factory.dart # Existing
│   │   ├── spotify_adapter.dart       # Existing
│   │   ├── youtube_music_adapter.dart # Existing
│   │   ├── apple_music_adapter.dart   # Existing
│   │   ├── jio_saavn_adapter.dart     # NEW
│   │   └── platform_connector_service.dart # NEW
│   └── analytics/
│       ├── firebase_analytics.dart    # NEW
│       └── analytics_service.dart     # NEW
├── features/
│   └── settings/
│       ├── connected_services_screen.dart # ENHANCED
│       ├── apple_music_auth_screen.dart   # NEW
│       └── jio_saavn_auth_screen.dart     # NEW
└── main.dart                          # ENHANCED with Firebase

backend/
├── src/
│   ├── routes/
│   │   ├── auth.ts                    # Existing
│   │   ├── oauth.ts                   # NEW
│   │   └── sync.ts                    # NEW
│   └── utils/
│       ├── youtube_music_session.ts   # NEW
│       └── token_refresh.ts           # NEW
└── prisma/
    └── schema.prisma                  # ENHANCED with PlatformConnection
```

---

## 12. Security Considerations

| Threat | Mitigation |
|--------|------------|
| Token interception | HTTPS only, certificate pinning, no token logging |
| Token theft at rest | FlutterSecureStorage encryption, biometric lock option |
| Refresh token replay | Refresh token rotation, one-time use |
| Man-in-the-middle | PKCE for all OAuth flows, state parameter validation |
| Unauthorized access | Short-lived access tokens, automatic expiry |
| Backend abuse | Rate limiting on `/oauth/*` endpoints, IP allowlisting |
| Data leakage | Platform tokens never leave device without user consent |

---

## 13. Testing Strategy

| Layer | Tests |
|-------|-------|
| Unit | Auth services, token vault, platform connectors |
| Widget | ConnectedServicesScreen, auth flows |
| Integration | Full OAuth flow mocks, adapter initialization |
| Firebase Test Lab | Android: Pixel 8, 7, OnePlus 12 / iOS: iPhone 15, 14 |
| Manual | Real OAuth flows with test accounts for each platform |

---

## 14. Conclusion

The Platform Connector feature provides a unified, secure, and extensible architecture for linking multiple music streaming services. The standardized integration pattern ensures new platforms can be added with minimal friction, while the backend provides centralized token management and security.

Firebase integration enables robust testing through Test Lab and production monitoring through Crashlytics and Analytics.
