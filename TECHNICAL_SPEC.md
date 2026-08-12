# May~be — Technical Specification & Implementation Roadmap

> This document defines the production-ready frontend strategy for May~be,
> a cross-platform music aggregator built with Flutter. It covers design,
> architecture, state management, styling, backend integration, and a phased
> implementation roadmap.

---

## 1. UI/UX Design Strategy

### 1.1 Design Principles

| Principle | Description |
|-----------|-------------|
| **Content-first** | Album art and playback controls dominate the UI; chrome is minimized |
| **Adaptive** | Theme, palette, and motion respond to the current track’s mood and artwork |
| **Platform-native feel** | iOS uses Cupertino-style sheets; Android uses Material 3; web uses responsive layouts |
| **Accessibility-first** | High-contrast support, semantic labels, keyboard navigation, screen-reader labels |
| **Performance-first** | 60fps scrolling, lazy media loading, skeleton screens, no jank |

### 1.2 User Flow Mapping

```
Onboarding
  → Platform OAuth Connection (Spotify / YTM / Apple Music)
    → Home Dashboard
      ├── Library
      ├── Search
      ├── Player
      └── Settings
        ├── Connected Services
        ├── Audio Quality
        ├── Download Settings
        └── Account / Biometric Lock
```

### 1.3 Wireframing Approach

- Low-fidelity: ASCII or paper sketches for screen hierarchy
- Mid-fidelity: Flutter layout prototypes using `Container`, `Card`, and `ListView`
- High-fidelity: Production screens with real data, adaptive themes, and micro-interactions
- Design tokens defined in `lib/shared/theme/app_theme.dart`

---

## 2. Technical Architecture

### 2.1 Modular Component Architecture

```
lib/
├── core/
│   ├── auth/           # OAuth, token vault, biometric auth
│   ├── audio/          # Audio engine, quality selector, platform implementations
│   ├── platform/       # Platform adapters
│   ├── theme/          # Adaptive theming, color extraction, mood detection
│   └── storage/        # Isar schema, download manager, background tasks
├── features/
│   ├── home/           # Home screen
│   ├── library/        # Unified library view
│   ├── search/         # Cross-platform search
│   ├── player/         # Now playing screen with visualizer
│   └── settings/       # Account, quality, storage, supporter
├── shared/
│   ├── models/         # Unified data models
│   ├── constants/      # Platform configs, app config
│   ├── providers/      # Riverpod providers
│   ├── router/         # GoRouter configuration
│   ├── theme/          # AppTheme, transitions
│   ├── utils/          # Result types, logger
│   └── widgets/        # Shared widgets
└── main.dart
```

### 2.2 Component Composition Strategy

- **Feature-scoped screens**: Each feature owns its screen, providers, and widgets
- **Shared widgets**: Reusable UI in `shared/widgets/` (e.g., `OptimizedNetworkImage`, `SongTile`, `PlatformIcon`)
- **Composition over inheritance**: Use widget composition for variants rather than subclassing
- **Adaptive widgets**: Platform-aware widgets that switch between Material and Cupertino styles

---

## 3. State Management

### 3.1 Solution: Riverpod 2.5 + Code Generation

| Layer | Tool | Purpose |
|-------|------|---------|
| **Dependency injection** | Riverpod `Provider` | Singletons: `TokenVault`, `BackendApiClient`, `PlatformAdapterFactory` |
| **Async data** | Riverpod `FutureProvider` | API calls: playlists, tracks, albums, artists |
| **Mutable state** | Riverpod `StateProvider` | Player state, queue, volume, repeat mode |
| **Streams** | Riverpod `StreamProvider` | Audio playback state, position, duration |
| **Side effects** | Riverpod `Notifier` / `NotifierProvider` | Auth flows, download queue management |

### 3.2 Rationale

- **Compile-safe**: No `context.read()` / `context.watch()` misuse
- **Testable**: Providers can be overridden in tests
- **No boilerplate**: Minimal setup compared to Redux Toolkit
- **Streaming-first**: Native `StreamProvider` aligns with `audio_service`

### 3.3 Example

```dart
final tokenVaultProvider = Provider<TokenVault>((ref) {
  return TokenVault(const FlutterSecureStorage());
});

final spotifyAdapterProvider = Provider<SpotifyAdapter>((ref) {
  return SpotifyAdapter(ref.watch(tokenVaultProvider));
});

final currentTrackProvider = StreamProvider<UnifiedTrack?>((ref) {
  final handler = ref.watch(audioHandlerProvider);
  return handler.when(
    data: (h) => h.currentTrackStream,
    loading: () => const Stream.empty(),
    error: (_, __) => const Stream.empty(),
  );
});
```

---

## 4. Styling Methodology

### 4.1 Approach: Material 3 + Dynamic Theme

- **Design tokens**: `ColorScheme.fromSeed()` with dynamic seed color from album art
- **Typography**: `TextTheme` scaled from `Theme.of(context)`
- **Spacing**: 8dp grid system (`EdgeInsets.all(16)`, `SizedBox(height: 24)`)
- **Components**: `Card`, `ListTile`, `SwitchListTile`, `FilledButton`
- **Adaptive**: `PageTransitionsTheme` with fade/slide based on mood speed

### 4.2 Adaptive Theming Pipeline

```
Album art URL
  → AlbumColorExtractor (quantize 16 colors)
    → ColorPalette { primary, secondary, accent, background, surface }
      → MoodDetector (energy, valence, tempo, acousticness)
        → MoodThemeConfig { animationSpeed, blurStyle }
          → ThemeData + PageTransitionsTheme
```

### 4.3 Dark / Light Support

- Light theme: `Brightness.light`, surface `#FAFAFA`
- Dark theme: `Brightness.dark`, surface `#121212`
- System preference detected via `MediaQuery.platformBrightnessOf(context)`

---

## 5. Backend Integration & Environment

### 5.1 Backend Stack

| Layer | Technology |
|-------|-----------|
| Runtime | Node.js 22+ |
| Framework | Fastify 4 |
| Database | PostgreSQL 16+ |
| ORM | Prisma 5 |
| Auth | Passkey / WebAuthn |
| Webhooks | Patreon, GitHub Sponsors, Open Collective |
| Analytics | PostHog proxy |

### 5.2 API Consumption Pattern

```dart
class BackendApiClient {
  late final Dio _dio;

  void initialize() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConfig.current.baseUrl,
      connectTimeout: Duration(seconds: 10),
      receiveTimeout: Duration(seconds: 15),
    ));
  }

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) async =>
      (await _dio.get(path, queryParameters: query)).data as T;

  Future<T> post<T>(String path, {dynamic data}) async =>
      (await _dio.post(path, data: data)).data as T;
}
```

### 5.3 Environment Configuration

| Variable | Purpose |
|----------|---------|
| `DATABASE_URL` | PostgreSQL connection string |
| `JWT_SECRET` | App auth token signing |
| `PATREON_WEBHOOK_SECRET` | Patreon webhook verification |
| `GITHUB_WEBHOOK_SECRET` | GitHub Sponsors webhook verification |
| `OPENCOLLECTIVE_WEBHOOK_SECRET` | Open Collective webhook verification |
| `POSTHOG_API_KEY` | Analytics key |
| `NODE_ENV` | `development` / `staging` / `production` |

### 5.4 Flutter Environment

- **Flavors**: `development`, `staging`, `production`
- **Backend URL**: Injected via `--dart-define=FLUTTER_ENV=...`
- **Secrets**: Never in client; only public OAuth client IDs in `lib/shared/constants/platforms.dart`

---

## 6. Implementation Roadmap

### Phase 0 — Project Initialization
1. Clone repository and verify Flutter 3.24+ / Dart 3.5+
2. Run `flutter pub get`
3. Run `flutter pub run build_runner build --delete-conflicting-outputs`
4. Verify `flutter analyze` passes with 0 non-test errors
5. Create `.env` from `.env.example` for backend

### Phase 1 — Core Infrastructure
1. Implement `TokenVault` with `FlutterSecureStorage`
2. Implement OAuth 2.0 PKCE flows for Spotify, YTM, Apple Music
3. Implement `PlatformAdapter` interface and adapters
4. Implement `BackendApiClient` with Dio
5. Set up Riverpod providers for auth and platform adapters

### Phase 2 — Audio Engine
1. Implement `SoundBridgeAudioHandler` with `audio_service`
2. Implement `QualitySelector` with tier-based filtering
3. Implement `GaplessPlayer` and `PrefetchBuffer`
4. Implement platform audio: iOS `AVAudioEngine`, Android `ExoPlayer`, Web `Web Audio API`
5. Integrate with `just_audio` for playback

### Phase 3 — UI Foundation
1. Implement `AppTheme` with light/dark themes
2. Implement `AdaptiveThemeNotifier` with color extraction and mood detection
3. Build shared widgets: `SongTile`, `AlbumCard`, `PlatformIcon`, `OptimizedNetworkImage`
4. Implement `VisualizerEffect` and `CircularVisualizer`
5. Set up `GoRouter` with ShellRoute and protected routes

### Phase 4 — Feature Screens
1. **Home**: Stats, recently played, playlists
2. **Library**: Tabs for playlists, tracks, albums, artists
3. **Search**: Cross-platform search with suggestions
4. **Player**: Full-screen player with controls, progress, visualizer
5. **Settings**: Connected services, quality, downloads, account, notifications, privacy

### Phase 5 — Offline & Background
1. Implement Isar schema: `DownloadedTrack`, `OfflinePlaylist`, `QueuedChange`, `EQPreset`, `AppSettings`
2. Implement `DownloadManager` with 3 concurrent downloads and LRU eviction
3. Implement `Workmanager` background tasks: token refresh, metadata sync, downloads
4. Implement iOS/Android platform channels for background audio

### Phase 6 — Backend & DevOps
1. Set up Fastify backend with Prisma + PostgreSQL
2. Implement auth, supporter, webhook, and analytics routes
3. Configure GitHub Actions CI/CD
4. Configure Fastlane for Play Store and TestFlight
5. Add `DEPLOYMENT.md`, `docker-compose.yml`, and build scripts

### Phase 7 — Testing & Optimization
1. Write unit tests for `TokenVault`, `QualitySelector`, `MetadataNormalizer`
2. Write widget tests for `SongTile`, `OptimizedNetworkImage`, `PlatformIcon`
3. Run `flutter test --coverage` and integrate with Codecov
4. Profile Flutter performance: DevTools timeline, memory, GPU
5. Optimize image loading, list scrolling, and audio buffering

### Phase 8 — Launch
1. Build release artifacts: APK, AAB, iOS app, web build
2. Upload to Play Console, App Store Connect, and hosting provider
3. Run smoke tests on physical devices
4. Monitor backend logs and analytics
5. Iterate based on crash reports and user feedback

---

## Appendix A: Technology Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| Framework | Flutter 3.24+ | Single codebase for iOS, Android, Web, Linux, macOS, Windows |
| Language | Dart 3.5+ | Null safety, sound typing, async/await |
| State | Riverpod 2.5 | Compile-safe, testable, stream-friendly |
| Navigation | GoRouter 14 | Declarative, deep linking, shell routes |
| Audio | just_audio + audio_service | Industry-standard Flutter audio stack |
| Auth | flutter_appauth | OAuth 2.0 PKCE without client secrets |
| Storage | Flutter Secure Storage + Isar | Encrypted tokens + local metadata DB |
| Networking | Dio + Pretty Dio Logger | Interceptors, logging, error handling |
| Backend | Fastify + Prisma + PostgreSQL | Fast, type-safe, scalable |
| CI/CD | GitHub Actions + Fastlane | Automated builds and store deployment |

## Appendix B: Environment Matrix

| Environment | Backend URL | Flutter Flavor | Purpose |
|-------------|-------------|----------------|---------|
| Development | `http://localhost:3000` | `development` | Local feature development |
| Staging | `https://staging.maybe.app` | `staging` | QA and beta testing |
| Production | `https://api.maybe.app` | `production` | Live user traffic |

## Appendix C: Success Metrics

| Metric | Target |
|--------|--------|
| Flutter analyzer errors | 0 non-test |
| Cold start time | < 2s on mid-range Android |
| Audio playback start | < 500ms after tap |
| Offline download speed | > 1 MB/s on Wi-Fi |
| Backend API latency | < 200ms p95 |
| Crash-free users | > 99.5% |
