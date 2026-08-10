# SoundBridge — Implementation Plan

## Goal
Build a cross-platform music aggregator (Web, iOS, Android) that unifies streaming from Spotify, YouTube Music, and Apple Music via client-side OAuth 2.0 flows, with adaptive theming, offline support, and zero-subscription monetization.

## Constraints & Boundaries
- **No server-side audio proxying** — all streams fetched directly from platform CDNs using user tokens
- **Client-side only token storage** — Flutter Secure Storage (OS Keychain/Keystore)
- **Flutter 3.24+ / Dart 3.5+** for cross-platform
- **Backend is minimal**: Fastify + TypeScript, only for app auth, donations, analytics
- **Monetization**: voluntary (Patreon/GitHub Sponsors + cosmetic store)
- **No ads, no tracking, no data sales**

## Phased Roadmap

### Phase 0: Foundation (Week 1)
- [ ] Initialize Flutter project with platforms: ios, android, web
- [ ] Configure `pubspec.yaml` with dependencies: flutter_riverpod, go_router, just_audio, audio_service, flutter_appauth, flutter_secure_storage, isar, dio, material_color_utilities, workmanager, rxdart
- [ ] Android: network_security_config.xml, ProGuard rules, minSdk 21
- [ ] iOS: Info.plist background modes (audio, fetch), LSApplicationQueriesSchemes
- [ ] Generate Isar schema: `flutter pub run build_runner build --delete-conflicting-outputs`

### Phase 1: Core Authentication (Week 2)
- [ ] Define core models: UnifiedTrack, UnifiedArtist, UnifiedAlbum, UnifiedPlaylist, TokenSet, StreamConfig, AudioFeatures, LibrarySummary, MoodTag, ColorPalette
- [ ] Implement TokenVault with FlutterSecureStorage (AES-256, encryptedSharedPreferences)
- [ ] Implement SpotifyAuthService with OAuth 2.0 PKCE (code_verifier, code_challenge S256)
- [ ] Implement PlatformConfig constants for Spotify, YouTube Music, Apple Music
- [ ] Create PlatformAdapter interface and SpotifyAdapter with Dio client
- [ ] Implement MetadataNormalizer for Spotify and YouTube Music responses
- [ ] Riverpod providers for tokenVault, spotifyAdapter, librarySummary, playlists

### Phase 2: YouTube Music & Apple Music Adapters (Week 3)
- [ ] YouTubeMusicAdapter: OAuth PKCE + internal API (youtubei/v1/player), stream extraction from streamingData.formats
- [ ] AppleMusicAdapter: MusicKit JS developer token + user token, MusicKit playback session
- [ ] PlatformAdapterFactory for dynamic adapter selection
- [ ] Cross-platform search aggregation across all connected services

### Phase 3: Audio Engine (Week 4)
- [ ] SoundBridgeAudioHandler extending BaseAudioHandler with just_audio
- [ ] AudioService init with notification channel config
- [ ] QualitySelector: tier filtering by user subscription, bitrate/format priority (LOSSLESS > VERY_HIGH > HIGH > MEDIUM)
- [ ] PrefetchBuffer: 2MB chunks, next-track pre-fetch at 50% playback
- [ ] GaplessPlayer: crossfade 2s via gain ramp
- [ ] Platform-specific implementations:
  - iOS: AVAudioEngine + AVAudioPlayerNode + 10-band parametric EQ
  - Android: ExoPlayer with Media3, crossfade enabled
  - Web: Web Audio API (AudioContext, AnalyserNode for visualizer)

### Phase 4: UI & Adaptive Theming (Week 5)
- [ ] GoRouter with ShellRoute (Home, Library, Search, Settings, Player/:trackId)
- [ ] AlbumColorExtractor: HTTP fetch → ImageCodec → thumbnail → quantization (16) → dominant colors → ColorPalette
- [ ] MoodDetector: energy/valence/tempo/acousticness → MoodTag
- [ ] MoodThemeConfig presets per MoodTag (colors, animationSpeed, blurStyle)
- [ ] AdaptiveThemeNotifier (Riverpod): applies blended palette + mood config → ThemeData with dynamic ColorScheme
- [ ] VisualizerEffect: CustomPainter with frequency bars + glow
- [ ] Main screens: Home (stats, recently played, playlists), Library (unified view), Search, Settings (accounts, storage, supporter tier)

### Phase 5: Offline Support (Week 6)
- [ ] Isar schema: DownloadedTrack, OfflinePlaylist, QueuedChange (with indexes)
- [ ] DownloadManager: queue (3 concurrent), 10GB limit, LRU eviction by playCount
- [ ] Background fetch: Workmanager periodic tasks (token refresh hourly, metadata sync)
- [ ] Offline playback: local file AudioSource, queue persistence
- [ ] SyncManager: conflict resolution (last-write-wins, platform-native preference)

### Phase 6: Backend & Monetization (Week 7)
- [ ] Fastify + TypeScript + Prisma (PostgreSQL)
- [ ] Endpoints: /health, /auth/register (Passkey), /auth/login, /supporter/status, /webhooks/patreon, /webhooks/github
- [ ] Prisma models: AppUser, SupporterStatus (tier: free|supporter|patron), DonationEvent
- [ ] CosmeticStore: themes, visualizers, player skins (one-time purchase via StoreKit/Play Billing)
- [ ] GitHub Sponsors / Open Collective integration for donations

### Phase 7: Polish & Release (Week 8)
- [ ] Error handling: AppResult<T> sealed class (Success/Failure), AppError enum with userMessage
- [ ] Logging: AppLogger with PrettyPrinter
- [ ] Security: certificate pinning (spotify.com, scdn.co, youtube.com, googlevideo.com, apple.com, mzstatic.com), code obfuscation (`--obfuscate --split-debug-info`)
- [ ] Performance: pagination for 10k+ playlists, stream URL refresh 5min before TTL, color extraction on isolate
- [ ] Accessibility audit, beta testing (TestFlight, Play Console internal)
- [ ] CI/CD: GitHub Actions → Fastlane → App Store / Play Store / Vercel (web)
- [ ] Documentation: README, CONTRIBUTING, ARCHITECTURE.md sync

## Data Flow Summary

```
User → OAuth PKCE (system browser) → Platform tokens (Keychain/Keystore)
       ↓
PlatformAdapter.fetch*() → MetadataNormalizer → Unified models → Isar cache
       ↓
QualitySelector.selectBestStream() → StreamConfig (URL, bitrate, format, TTL)
       ↓
AudioHandler.setQueue() → just_audio ConcatenatingAudioSource → Platform player
       ↓
NowPlaying → AlbumColorExtractor + MoodDetector → AdaptiveThemeNotifier → ThemeData
```

## Failure Modes & Mitigations

| Failure | Mitigation |
|---------|------------|
| Token expired mid-playback | Background refresh 5min before TTL; retry with fresh token |
| Stream URL 404/403 | Fallback to next quality tier; surface AppError.streamUnavailable |
| Network offline | Local-first UI from Isar; DownloadManager queues when online |
| Storage full | LRU eviction by playCount; user prompt to free space |
| Platform API changes | Adapter pattern isolates changes; versioned internal API clients |

## Validation Checklist

- [ ] All three platforms authenticate via PKCE/MusicKit
- [ ] Library summary shows playlists/tracks/albums/artists from each
- [ ] Playback starts < 2s on 320kbps, < 5s on lossless
- [ ] Gapless transition audible between queued tracks
- [ ] Theme updates within 500ms of track change
- [ ] Offline download completes, plays in airplane mode
- [ ] Supporter tier reflects Patreon/GitHub webhook within 60s
- [ ] Release builds pass `flutter analyze`, `flutter test`, `dart format --set-exit-if-changed`

## Open Questions (Resolve Before Phase 1)

1. **Apple Music playback**: Use MusicKit JS web playback token on all platforms, or native MusicKit (iOS) + custom ExoPlayer source (Android)? → *Recommend: MusicKit JS token everywhere for consistency*
2. **YouTube Music API stability**: Internal API may change; maintain fallback to yt-dlp-style extraction? → *Recommend: versioned client with feature flags*
3. **Web audio CORS**: Platform CDNs may block direct fetch; need signed URLs or proxy? → *Recommend: test spclient/youtubei CORS headers; if blocked, minimal backend proxy for web only*
4. **Equalizer persistence**: Per-genre presets saved locally? → *Recommend: yes, Isar collection EQPreset*

---

## Next Action
Begin Phase 0: initialize Flutter project and configure platform-specific files.