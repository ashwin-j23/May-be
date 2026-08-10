# SoundBridge — System Architecture

## 1. Overview

SoundBridge is a cross-platform music aggregator (Web, iOS, Android) that unifies streaming from third-party services (Spotify, YouTube Music, Apple Music) through user-authenticated OAuth 2.0 flows. The app acts as a client-side aggregator: metadata and audio streams are fetched directly from source platforms using the user's own authenticated session, eliminating middleman API injection and preserving the user's native subscription quality.

## 2. Design Principles

1. **User-Owned Session** — The app never proxies audio through its own servers. Streams are pulled directly from platform CDNs using the logged-in user's bearer token.
2. **Zero-Trust Local Storage** — Tokens and media are stored encrypted on-device only.
3. **Quality Preservation** — The stream selector always prefers the highest available bitrate the user's subscription permits.
4. **Offline-First** — Metadata and queue state are local-first; sync is opportunistic.
5. **Privacy-First Monetization** — No ads, no tracking, no data sales. Revenue is voluntary.

## 3. System Context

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
│                      SoundBridge Application                      │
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

## 4. Authentication Architecture

### 4.1 OAuth 2.0 PKCE Flow

```text
1. App generates random code_verifier (43–128 chars, [A-Z]/[a-z]/[0-9]/"-"/"."/"_"/"~")
2. App computes code_challenge = BASE64URL(SHA256(code_verifier))
3. App opens platform authorization URL with:
   - response_type=code
   - client_id
   - redirect_uri
   - code_challenge
   - code_challenge_method=S256
4. User authenticates in system browser / ASWebAuthenticationSession
5. Platform redirects to redirect_uri with authorization code
6. App exchanges code + code_verifier for tokens (no client_secret required)
7. Access token stored in OS Keychain / Keystore; refresh token alongside
```

### 4.2 Token Lifecycle

| Token | Lifespan | Storage | Refresh |
|--------|----------|---------|---------|
| Spotify access token | ~1 hour | Flutter Secure Storage | Background refresh before expiry |
| YouTube Music access token | ~1 hour | Flutter Secure Storage | Background refresh before expiry |
| Apple Music developer token | ~6 months | Flutter Secure Storage | Generated from MusicKit private key |
| Apple Music user token | ~6 months | Flutter Secure Storage | MusicKit JS auto-refresh |

### 4.3 Token Vault Implementation

```dart
class TokenVault {
  static const _prefix = 'sb_token_';

  Future<void> saveTokens(String platform, TokenSet tokens) async {
    final secure = FlutterSecureStorage(
      aOptions: AndroidOptions(
        encryptedSharedPreferences: true,
      ),
    );

    await secure.write(
      key: '${_prefix}${platform}_access',
      value: tokens.accessToken,
    );

    if (tokens.refreshToken != null) {
      await secure.write(
        key: '${_prefix}${platform}_refresh',
        value: tokens.refreshToken,
      );
    }

    await secure.write(
      key: '${_prefix}${platform}_expires',
      value: tokens.expiresAt.toIso8601String(),
    );
  }

  Future<TokenSet?> getTokens(String platform) async {
    final secure = FlutterSecureStorage();
    final access = await secure.read(key: '${_prefix}${platform}_access');
    final refresh = await secure.read(key: '${_prefix}${platform}_refresh');
    final expiresStr = await secure.read(key: '${_prefix}${platform}_expires');

    if (access == null || expiresStr == null) return null;

    return TokenSet(
      accessToken: access,
      refreshToken: refresh,
      expiresAt: DateTime.parse(expiresStr),
    );
  }

  Future<void> clearTokens(String platform) async {
    final secure = FlutterSecureStorage();
    await secure.delete(key: '${_prefix}${platform}_access');
    await secure.delete(key: '${_prefix}${platform}_refresh');
    await secure.delete(key: '${_prefix}${platform}_expires');
  }
}
```

## 5. Data Fetching Architecture

### 5.1 Platform Adapter Interface

```dart
abstract class PlatformAdapter {
  Future<AuthResult> authenticate();
  Future<void> logout();
  Future<bool> isAuthenticated();

  Future<LibrarySummary> fetchLibrarySummary();
  Future<List<UnifiedPlaylist>> fetchPlaylists({int limit = 50, int offset = 0});
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId);
  Future<List<UnifiedTrack>> fetchSavedTracks({int limit = 50, int offset = 0});
  Future<List<UnifiedAlbum>> fetchSavedAlbums({int limit = 50, int offset = 0});
  Future<List<UnifiedArtist>> fetchFollowedArtists({int limit = 50, int offset = 0});

  Future<StreamConfig> getStreamUrl(UnifiedTrack track, AudioQuality preferredQuality);
  Future<AudioFeatures?> getAudioFeatures(String trackId);
}
```

### 5.2 Stream Extraction Strategy

#### Spotify
```
Endpoint: https://spclient.wg.spotify.com/playback/v1/track/{track_id}?format=mp3
Headers:
  Authorization: Bearer {access_token}
  App-Platform: iOS
Response:
  {
    "cdn_urls": ["https://...scdn.co/...mp3"],
    "file_id": "...",
    "format_id": 11
  }
Fallback: If spclient fails, use Spotify Web API `track/{id}` to get
external_urls.spotify and parse the streaming URL from the native app
protocol if available. Otherwise, fall back to 320kbps direct CDN link.
```

#### YouTube Music
```
Endpoint: POST https://music.youtube.com/youtubei/v1/player
Body:
  {
    videoId: "{video_id}",
    context: {
      client: {
        clientName: "WEB_REMIX",
        clientVersion: "1.20240101.01.00",
        hl: "en",
        gl: "US"
      }
    }
  }
Response streamingData.formats:
  - Filter for audioQuality == "HIGH" or "MEDIUM"
  - Sort by bitrate descending
  - Return highest bitrate mimeType: audio/mp4; audio/webm URL
Token: OAuth 2.0 access token in Authorization header
```

#### Apple Music
```
MusicKit JS fetches catalog songs via:
  /v1/catalog/{storefront}/songs/{id}
Playback via:
  music.playback({ ... }) returns a playback token
  AVPlayer item is constructed with the playback URL
Note: Apple Music API does not expose direct audio URLs for copyright
reasons. The app uses MusicKit's built-in playback mechanism and
captures the audio stream locally via AVAudioEngine (iOS) or
ExoPlayer (Android) using the MusicKit playback session.
```

### 5.3 Metadata Normalization

```dart
class MetadataNormalizer {
  static UnifiedTrack normalizeSpotifyTrack(dynamic json) {
    return UnifiedTrack(
      id: const Uuid().v4(), // internal UUID
      sourceId: json['id'],
      platform: Platform.spotify,
      title: json['name'],
      artists: (json['artists'] as List)
          .map((a) => UnifiedArtist(
                id: a['id'],
                sourceId: a['id'],
                platform: Platform.spotify,
                name: a['name'],
                imageUrl: null,
                genres: [],
              ))
          .toList(),
      album: UnifiedAlbum(
        id: json['album']['id'],
        sourceId: json['album']['id'],
        platform: Platform.spotify,
        title: json['album']['name'],
        coverUrl: json['album']['images']?.first['url'] ?? '',
        releaseDate: DateTime.tryParse(json['album']['release_date']) ?? DateTime.now(),
        tracks: [],
      ),
      duration: json['duration_ms'],
      genre: [],
      mood: [],
      colorPalette: null,
      bitrate: 320,
      format: AudioFormat.mp3,
      streamUrl: null,
      playCount: 0,
      lastPlayed: DateTime.now(),
      isLocal: false,
    );
  }

  static UnifiedTrack normalizeYTMResponse(dynamic json) {
    // Normalize YouTube Music internal API response
    final videoDetails = json['videoDetails'];
    return UnifiedTrack(
      id: const Uuid().v4(),
      sourceId: videoDetails['videoId'],
      platform: Platform.youtubeMusic,
      title: videoDetails['title'],
      artists: [UnifiedArtist(
        id: videoDetails['channelId'],
        sourceId: videoDetails['channelId'],
        platform: Platform.youtubeMusic,
        name: videoDetails['author'],
        imageUrl: null,
        genres: [],
      )],
      album: UnifiedAlbum(
        id: videoDetails['videoId'],
        sourceId: videoDetails['videoId'],
        platform: Platform.youtubeMusic,
        title: videoDetails['title'],
        coverUrl: videoDetails['thumbnail']['thumbnails']?.last['url'] ?? '',
        releaseDate: DateTime.tryParse(videoDetails['uploadDate']) ?? DateTime.now(),
        tracks: [],
      ),
      duration: int.tryParse(videoDetails['lengthSeconds'] ?? '0') * 1000,
      genre: [],
      mood: [],
      colorPalette: null,
      bitrate: 320,
      format: AudioFormat.mp4,
      streamUrl: null,
      playCount: 0,
      lastPlayed: DateTime.now(),
      isLocal: false,
    );
  }
}
```

## 6. Audio Pipeline Architecture

### 6.1 Quality Selection Algorithm

```dart
class QualitySelector {
  static const _qualityTiers = <AudioQualityConfig>[
    AudioQualityConfig(name: 'LOSSLESS', bitrate: 1411, formats: ['flac', 'alac']),
    AudioQualityConfig(name: 'VERY_HIGH', bitrate: 320, formats: ['mp3', 'aac', 'mp4']),
    AudioQualityConfig(name: 'HIGH', bitrate: 256, formats: ['aac']),
    AudioQualityConfig(name: 'MEDIUM', bitrate: 128, formats: ['aac', 'mp3']),
  ];

  Future<StreamConfig> selectBestStream(
    PlatformAdapter adapter,
    UnifiedTrack track,
    UserSubscriptionTier userTier,
  ) async {
    final availableStreams = await adapter.getStreamUrl(track, AudioQuality.lossless);

    final tierFiltered = availableStreams.streams.where((stream) {
      if (userTier == UserSubscriptionTier.premium) return true;
      return stream.bitrate <= 160;
    }).toList();

    if (tierFiltered.isEmpty) {
      return availableStreams;
    }

    tierFiltered.sort((a, b) {
      final bitrateDiff = b.bitrate - a.bitrate;
      if (bitrateDiff != 0) return bitrateDiff;

      const formatPriority = <String, int>{
        'flac': 0,
        'alac': 1,
        'mp3': 2,
        'aac': 3,
        'mp4': 4,
      };

      final aPriority = formatPriority[a.format] ?? 999;
      final bPriority = formatPriority[b.format] ?? 999;
      return aPriority - bPriority;
    });

    return StreamConfig(
      url: tierFiltered.first.url,
      bitrate: tierFiltered.first.bitrate,
      format: tierFiltered.first.format,
      expiresAt: availableStreams.expiresAt,
    );
  }
}
```

### 6.2 Audio Engine (Flutter)

```dart
class SoundBridgeAudioHandler extends BaseAudioHandler {
  final AudioPlayer _player = AudioPlayer();
  final ConcatenatingAudioSource _playlist = ConcatenatingAudioSource(children: []);
  final StreamController<PlaybackState> _playbackStateController = StreamController.broadcast();

  SoundBridgeAudioHandler() {
    _setupPlayer();
  }

  void _setupPlayer() {
    _player.playbackEventStream.map(_transformEvent).pipe(playbackState);
    _player.playerStateStream.listen((state) {
      _playbackStateController.add(state);
    });
  }

  PlaybackState _transformEvent(PlaybackEvent event) {
    return PlaybackState(
      controls: [
        MediaControl.pause,
        MediaControl.stop,
        MediaControl.skipToNext,
        MediaControl.skipToPrevious,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 3],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[_player.processingState] ?? AudioProcessingState.idle,
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    );
  }

  @override
  Future<void> setQueue(List<MediaItem> mediaItems) async {
    final audioSources = mediaItems.map((item) {
      return AudioSource.uri(
        Uri.parse(item.extras!['stream_url'] as String),
        tag: item,
      );
    }).toList();

    await _playlist.clear();
    await _playlist.addAll(audioSources);
    await _player.setAudioSource(_playlist);
  }

  @override
  Future<void> play() => _player.play();
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> seek(Duration position) => _player.seek(position);
  @override
  Future<void> skipToNext() => _player.seekToNext();
  @override
  Future<void> skipToPrevious() => _player.seekToPrevious();
}
```

### 6.3 Platform Audio Implementation

#### iOS — AVAudioEngine + AVAudioPlayerNode

```swift
import AVFoundation

class IOSAudioPlayer: NSObject {
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private var equalizer: AVAudioUnitEQ?

    override init() {
        super.init()
        setupAudioEngine()
    }

    private func setupAudioEngine() {
        engine.attach(playerNode)

        equalizer = AVAudioUnitEQ(numberOfBands: 10)
        engine.attach(equalizer!)

        engine.connect(playerNode, to: equalizer!, format: nil)
        engine.connect(equalizer!, to: engine.mainMixerNode, format: nil)

        try? engine.start()
    }

    func play(url: URL) {
        let file = try? AVAudioFile(forReading: url)
        playerNode.scheduleFile(file, at: nil)
        playerNode.play()
    }

    func setEqualizerBands(for genre: String) {
        guard let eq = equalizer else { return }

        eq.bands.forEach { band in
            band.filterType = .parametric
            band.bypass = true
        }

        let presets: [String: [AVAudioUnitEQFilterParameters]] = [
            "electronic": [
                .init(filterType: .lowShelf, frequency: 60, gain: 3, bandwidth: 0.5),
                .init(filterType: .parametric, frequency: 10000, gain: 4, bandwidth: 1.0),
            ],
            "classical": [
                .init(filterType: .parametric, frequency: 3000, gain: 2, bandwidth: 0.5),
                .init(filterType: .highShelf, frequency: 8000, gain: 3, bandwidth: 0.5),
            ],
        ]

        if let settings = presets[genre] {
            for (index, setting) in settings.enumerated() {
                guard index < eq.bands.count else { break }
                let band = eq.bands[index]
                band.filterType = setting.filterType
                band.frequency = setting.frequency
                band.gain = setting.gain
                band.bandwidth = setting.bandwidth
                band.bypass = false
            }
        }
    }
}
```

#### Android — ExoPlayer

```kotlin
import android.content.Context
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer

class AndroidAudioPlayer(private val context: Context) {
    private val exoPlayer = ExoPlayer.Builder(context)
        .setAudioAttributes(
            androidx.media3.common.AudioAttributes.Builder()
                .setContentType(androidx.media3.common.C.CONTENT_TYPE_MUSIC)
                .setUsage(androidx.media3.common.C.USAGE_MEDIA)
                .build(),
            true
        )
        .setHandleAudioBecomingNoisy(true)
        .build()

    init {
        exoPlayer.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(playbackState: Int) {
                if (playbackState == Player.STATE_ENDED) {
                    // Trigger next track
                }
            }
        })
    }

    fun play(streamUrl: String) {
        val mediaItem = MediaItem.fromUri(streamUrl)
        exoPlayer.setMediaItem(mediaItem)
        exoPlayer.prepare()
        exoPlayer.play()
    }

    fun setGaplessTransitionEnabled(enabled: Boolean) {
        exoPlayer.setMediaSourceFactory(
            DefaultMediaSourceFactory(context)
                .setDashChunkSourceFactory(…)
                .setEnableCrossfade(enabled)
        )
    }

    fun release() {
        exoPlayer.release()
    }
}
```

#### Web — Web Audio API

```typescript
class WebAudioEngine {
  private audioContext: AudioContext | null = null;
  private source: AudioBufferSourceNode | null = null;
  private gainNode: GainNode | null = null;
  private analyser: AnalyserNode | null = null;

  async init() {
    if (this.audioContext) return;

    this.audioContext = new AudioContext();
    this.gainNode = this.audioContext.createGain();
    this.analyser = this.audioContext.createAnalyser();
    this.analyser.fftSize = 256;

    this.gainNode.connect(this.analyser);
    this.analyser.connect(this.audioContext.destination);
  }

  async play(url: string): Promise<void> {
    if (!this.audioContext) await this.init();

    const response = await fetch(url);
    const arrayBuffer = await response.arrayBuffer();
    const audioBuffer = await this.audioContext!.decodeAudioData(arrayBuffer);

    this.source = this.audioContext!.createBufferSource();
    this.source.buffer = audioBuffer;
    this.source.connect(this.gainNode!);
    this.source.start();
  }

  getFrequencyData(): Uint8Array {
    if (!this.analyser) return new Uint8Array(0);
    const dataArray = new Uint8Array(this.analyser.frequencyBinCount);
    this.analyser.getByteFrequencyData(dataArray);
    return dataArray;
  }
}
```

## 7. Adaptive Theming System

### 7.1 Color Extraction Pipeline

```dart
class AlbumColorExtractor {
  static const _maxColors = 5;
  static const _quantization = 16;

  static Future<ColorPalette> extractFromUrl(String imageUrl) async {
    final httpClient = HttpClient();
    final request = await httpClient.getUrl(Uri.parse(imageUrl));
    final response = await request.close();
    final bytes = await consolidateHttpClientResponseBytes(response);

    final codec = await instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;

    final scale = 100.0 / max(image.width, image.height);
    final thumb = await ui.Image.thumbnail(image, width: (image.width * scale).round());

    final byteData = await thumb.toByteData(format: ui.ImageByteFormat.rawRgba);
    final pixels = byteData!.buffer.asUint8List();

    final colorMap = <String, int>{};

    for (var i = 0; i < pixels.length; i += 4) {
      final r = (pixels[i] / _quantization).floor() * _quantization;
      final g = (pixels[i + 1] / _quantization).floor() * _quantization;
      final b = (pixels[i + 2] / _quantization).floor() * _quantization;
      final key = '$r,$g,$b';

      colorMap[key] = (colorMap[key] ?? 0) + 1;
    }

    final dominant = colorMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final colors = dominant.take(_maxColors).map((e) {
      final parts = e.key.split(',').map(int.parse).toList();
      return Color.fromARGB(255, parts[0], parts[1], parts[2]);
    }).toList();

    return ColorPalette(
      primary: colors[0],
      secondary: colors[1],
      accent: colors[2],
      background: _generateBackground(colors[0]),
      surface: _generateSurface(colors[0]),
    );
  }

  static Color _generateBackground(Color primary) {
    final hsl = HSLColor.fromColor(primary);
    return hsl.withLightness(max(hsl.lightness - 0.5, 0.05)).toColor();
  }

  static Color _generateSurface(Color primary) {
    final hsl = HSLColor.fromColor(primary);
    return hsl.withLightness(min(hsl.lightness + 0.1, 0.3)).toColor();
  }
}
```

### 7.2 Mood Detection

```dart
class MoodDetector {
  static MoodTag detect(UnifiedTrack track) {
    final features = track.audioFeatures;

    if (features == null) return MoodTag.chill;

    if (features.energy > 0.8 && features.valence > 0.6) return MoodTag.energetic;
    if (features.energy < 0.3 && features.valence < 0.4) return MoodTag.calm;
    if (features.valence < 0.3 && features.tempo < 100) return MoodTag.sad;
    if (features.valence > 0.7 && features.tempo > 120) return MoodTag.happy;
    if (features.acousticness < 0.3 && features.energy > 0.7) return MoodTag.dark;

    return MoodTag.chill;
  }
}

enum MoodTag { happy, sad, energetic, calm, dark, romantic, chill }

class MoodThemeConfig {
  final Color primary;
  final Color secondary;
  final Color background;
  final double animationSpeed;
  final BlurStyle blurStyle;

  const MoodThemeConfig({
    required this.primary,
    required this.secondary,
    required this.background,
    required this.animationSpeed,
    this.blurStyle = BlurStyle.normal,
  });

  static const Map<MoodTag, MoodThemeConfig> presets = {
    MoodTag.happy: MoodThemeConfig(
      primary: Color(0xFFFFD93D),
      secondary: Color(0xFFFF6B6B),
      background: Color(0xFFFFF9E6),
      animationSpeed: 1.2,
    ),
    MoodTag.sad: MoodThemeConfig(
      primary: Color(0xFF6C5B7B),
      secondary: Color(0xFF355C7D),
      background: Color(0xFF1A1A2E),
      animationSpeed: 0.8,
    ),
    MoodTag.energetic: MoodThemeConfig(
      primary: Color(0xFFFF006E),
      secondary: Color(0xFFFB5607),
      background: Color(0xFF2D00F7),
      animationSpeed: 1.5,
    ),
    MoodTag.calm: MoodThemeConfig(
      primary: Color(0xFF57A773),
      secondary: Color(0xFF38B000),
      background: Color(0xFFE8F5E9),
      animationSpeed: 0.7,
    ),
    MoodTag.dark: MoodThemeConfig(
      primary: Color(0xFF7400B8),
      secondary: Color(0xFF6930C3),
      background: Color(0xFF10002B),
      animationSpeed: 0.9,
      blurStyle: BlurStyle.outer,
    ),
    MoodTag.chill: MoodThemeConfig(
      primary: Color(0xFF4895EF),
      secondary: Color(0xFF4CC9F0),
      background: Color(0xFFF8F9FA),
      animationSpeed: 1.0,
    ),
  };
}
```

### 7.3 Theme Provider (Riverpod)

```dart
final adaptiveThemeProvider = ChangeNotifierProvider<AdaptiveThemeNotifier>((ref) {
  return AdaptiveThemeNotifier();
});

class AdaptiveThemeNotifier extends ChangeNotifier {
  ThemeData _currentTheme = ThemeData.light();
  Color _primaryColor = Colors.blue;
  Color _secondaryColor = Colors.purple;
  double _animationSpeed = 1.0;

  ThemeData get currentTheme => _currentTheme;

  Future<void> applyTrackTheme(UnifiedTrack track) async {
    final palette = await AlbumColorExtractor.extractFromUrl(track.album.coverUrl);
    final mood = MoodDetector.detect(track);
    final moodConfig = MoodThemeConfig.presets[mood]!;

    _primaryColor = palette.primary;
    _secondaryColor = palette.secondary;
    _animationSpeed = moodConfig.animationSpeed;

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
          TargetPlatform.android: _FadeTransitionBuilder(_animationSpeed),
          TargetPlatform.iOS: _FadeTransitionBuilder(_animationSpeed),
        },
      ),
    );

    notifyListeners();
  }
}
```

## 8. Offline Architecture

### 8.1 Isar Schema

```dart
part 'offline_schema.g.dart';

@collection
class DownloadedTrack {
  Id id;

  @Index()
  late String trackId;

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

enum ChangeType { create, update, delete, add, remove }
enum ChangeStatus { pending, syncing, completed, failed }
```

### 8.2 Download Manager

```dart
class DownloadManager {
  static const _maxConcurrent = 3;
  static const _maxStorageBytes = 10 * 1024 * 1024 * 1024; // 10 GB

  final List<DownloadTask> _queue = [];
  bool _isProcessing = false;
  int _activeDownloads = 0;

  final Isar isar;
  final StreamController<DownloadProgress> progressController = StreamController.broadcast();

  DownloadManager(this.isar);

  Future<void> enqueue(UnifiedTrack track, AudioQuality quality) async {
    if (await isar.downloadedTracks.where().trackIdEqualTo(track.id).findFirst() != null) {
      return;
    }

    final estimatedSize = _estimateSize(track, quality);
    final usedSpace = await _calculateUsedSpace();

    if (usedSpace + estimatedSize > _maxStorageBytes) {
      await _freeSpace(estimatedSize);
    }

    _queue.add(DownloadTask(track: track, quality: quality));
    _processQueue();
  }

  Future<void> _processQueue() async {
    if (_isProcessing || _queue.isEmpty || _activeDownloads >= _maxConcurrent) return;

    _isProcessing = true;
    final task = _queue.removeAt(0);

    _activeDownloads++;
    progressController.add(DownloadProgress(task.track.id, 0.0, DownloadStatus.started));

    try {
      final streamUrl = await PlatformAdapterFactory.getAdapter(task.track.platform)
          .getStreamUrl(task.track, task.quality);

      final response = await HttpClient().getUrl(Uri.parse(streamUrl.url));
      final httpResponse = await response.close();
      final contentLength = httpResponse.contentLength;

      final filePath = await _getLocalFilePath(task.track);
      final file = File(filePath);
      await file.create(recursive: true);

      final sink = file.openWrite();
      var received = 0;

      await for (final chunk in httpResponse) {
        sink.add(chunk);
        received += chunk.length;
        final progress = contentLength > 0 ? received / contentLength : 0.0;
        progressController.add(DownloadProgress(task.track.id, progress, DownloadStatus.downloading));
      }

      await sink.flush();
      await sink.close();

      await isar.writeTxn(() async {
        await isar.downloadedTracks.put(DownloadedTrack(
          trackId: task.track.id,
          platform: task.track.platform.name,
          title: task.track.title,
          artist: task.track.artists.map((a) => a.name).join(', '),
          album: task.track.album.title,
          coverUrl: task.track.album.coverUrl,
          filePath: filePath,
          fileSizeBytes: received,
          durationMs: task.track.duration,
          quality: task.quality,
          downloadedAt: DateTime.now(),
          lastPlayedAt: DateTime.now(),
        ));
      });

      progressController.add(DownloadProgress(task.track.id, 1.0, DownloadStatus.completed));
    } catch (e) {
      progressController.add(DownloadProgress(task.track.id, 0.0, DownloadStatus.failed, error: e.toString()));
    } finally {
      _activeDownloads--;
      _isProcessing = false;
      _processQueue();
    }
  }

  Future<int> _calculateUsedSpace() async {
    return await isar.downloadedTracks.where().fileSizeBytesProperty().sum() ?? 0;
  }

  Future<void> _freeSpace(int requiredBytes) async {
    final tracks = await isar.downloadedTracks.where().sortByPlayCount().findAll();

    var freed = 0;
    for (final track in tracks) {
      if (freed >= requiredBytes) break;

      final file = File(track.filePath);
      if (await file.exists()) {
        await file.delete();
        freed += track.fileSizeBytes;
        await isar.writeTxn(() async {
          await isar.downloadedTracks.delete(track.id);
        });
      }
    }
  }

  int _estimateSize(UnifiedTrack track, AudioQuality quality) {
    final bitrate = quality == AudioQuality.lossless ? 1411 : 320;
    final durationSeconds = track.duration / 1000;
    return ((bitrate * 1000 / 8) * durationSeconds).round();
  }

  Future<String> _getLocalFilePath(UnifiedTrack track) async {
    final dir = await getApplicationDocumentsDirectory();
    final platformDir = Directory('${dir.path}/downloads/${track.platform.name}');
    await platformDir.create(recursive: true);

    final safeTitle = track.title.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return '${platformDir.path}/${safeTitle}_${track.id}.mp3';
  }
}

class DownloadTask {
  final UnifiedTrack track;
  final AudioQuality quality;
  DownloadTask({required this.track, required this.quality});
}

class DownloadProgress {
  final String trackId;
  final double progress;
  final DownloadStatus status;
  final String? error;

  DownloadProgress(this.trackId, this.progress, this.status, {this.error});
}

enum DownloadStatus { started, downloading, completed, failed }
```

## 9. Backend Services

### 9.1 Backend Role

The backend is **minimal and stateless**. Its only responsibilities are:
- App-level authentication (Passkey / WebAuthn for app features)
- Donation / supporter tier verification (Patreon / GitHub Sponsors webhooks)
- Analytics aggregation (PostHog proxy)
- Rate-limit proxy for metadata endpoints (optional, for abuse protection)

**The backend never handles user tokens or audio streams.**

### 9.2 API Schema (Fastify + TypeScript)

```typescript
import Fastify from 'fastify';
import { PrismaClient } from '@prisma/client';
import cors from '@fastify/cors';
import rateLimit from '@fastify/rate-limit';

const fastify = Fastify({ logger: true });
const prisma = new PrismaClient();

fastify.register(cors, { origin: true });
fastify.register(rateLimit, { max: 100, timeWindow: '1 minute' });

// Health check
fastify.get('/health', async () => ({ status: 'ok', timestamp: Date.now() }));

// App-level auth (Passkey)
fastify.post('/auth/register', async (request, reply) => {
  const { username } = request.body as { username: string };
  // Passkey registration flow
  return { challenge: generateChallenge() };
});

fastify.post('/auth/login', async (request, reply) => {
  const { username } = request.body as { username: string };
  // Passkey authentication flow
  return { token: generateAppToken(username) };
});

// Supporter status
fastify.get('/supporter/status', async (request, reply) => {
  const userId = request.user.id;
  const status = await prisma.supporterStatus.findUnique({
    where: { userId },
  });
  return { tier: status?.tier ?? 'free', benefits: status?.benefits ?? [] };
});

// Donation webhooks
fastify.post('/webhooks/patreon', async (request, reply) => {
  // Verify Patreon webhook signature
  const event = request.body;
  await prisma.supporterStatus.upsert({
    where: { userId: event.userId },
    update: { tier: event.tier, active: true },
    create: { userId: event.userId, tier: event.tier, active: true },
  });
  return { received: true };
});

fastify.listen({ port: process.env.PORT ? parseInt(process.env.PORT) : 3000 });
```

### 9.3 Database Schema (Prisma)

```prisma
generator client {
  provider = "prisma-client-js"
}

datasource db {
  provider = "postgresql"
  url      = env("DATABASE_URL")
}

model AppUser {
  id        String   @id @default(cuid())
  username  String   @unique
  createdAt DateTime @default(now())
  supporter SupporterStatus?

  @@map("app_users")
}

model SupporterStatus {
  id           String   @id @default(cuid())
  userId       String   @unique
  user         AppUser  @relation(fields: [userId], references: [id])
  tier         String   @default("free") // free | supporter | patron
  active       Boolean  @default(false)
  expiresAt    DateTime?
  benefits     String[] // JSON array of benefit keys
  createdAt    DateTime @default(now())
  updatedAt    DateTime @updatedAt

  @@map("supporter_statuses")
}

model DonationEvent {
  id          String   @id @default(cuid())
  userId      String
  amountCents Int
  currency    String   @default("USD")
  provider    String   // patreon | github | opencollective
  eventType   String   // subscription_created | subscription_cancelled | donation
  metadata    String?  @db.Text
  createdAt   DateTime @default(now())

  @@map("donation_events")
}
```

## 10. Cross-Cutting Concerns

### 10.1 Error Handling Strategy

```dart
sealed class AppResult<T> {
  const AppResult();
}

class Success<T> extends AppResult<T> {
  final T data;
  const Success(this.data);
}

class Failure<T> extends AppResult<T> {
  final AppError error;
  const Failure(this.error);
}

enum AppError {
  network,
  authExpired,
  streamUnavailable,
  storageFull,
  unknown;
}

extension AppErrorExtension on AppError {
  String get userMessage {
    switch (this) {
      case AppError.network:
        return 'Network unavailable. Please check your connection.';
      case AppError.authExpired:
        return 'Session expired. Please re-authenticate.';
      case AppError.streamUnavailable:
        return 'This track is unavailable for streaming.';
      case AppError.storageFull:
        return 'Storage full. Please free space or reduce download quality.';
      case AppError.unknown:
        return 'An unexpected error occurred.';
    }
  }
}
```

### 10.2 Logging

```dart
class AppLogger {
  static final _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 2,
      errorCount: 3,
      lineLength: 80,
    ),
  );

  static void d(String tag, String message) => _logger.d('[$tag] $message');
  static void i(String tag, String message) => _logger.i('[$tag] $message');
  static void w(String tag, String message, {Object? error}) => _logger.w('[$tag] $message', error: error);
  static void e(String tag, String message, {Object? error, StackTrace? stackTrace}) =>
      _logger.e('[$tag] $message', error: error, stackTrace: stackTrace);
}
```

## 11. Security Specifications

1. **No token exfiltration** — All tokens stay on-device in OS Keychain / Keystore. Backend never touches them.
2. **Certificate pinning** — Pin platform CDN certificates to prevent MITM.
3. **No embedded secrets** — Client IDs are public OAuth clients; no client secrets in the app.
4. **Encrypted local storage** — Isar DB is AES-256 encrypted via flutter_secure_storage.
5. **No PII logging** — Analytics are anonymized; no usernames, emails, or listening history sent to backend.
6. **Obfuscation** — Dart/Flutter code obfuscation enabled for release builds (`--obfuscate --split-debug-info`).

## 12. Scalability & Performance

| Concern | Solution |
|---------|----------|
| Large playlists (10k+ tracks) | Pagination + lazy loading in UI |
| Stream URL expiry | Background refresh 5 minutes before TTL |
| Audio buffer underruns | 2 MB prefetch buffer + adaptive bitrate fallback |
| Color extraction jank | Isolate + compute() on isolate thread |
| Large offline libraries | Isar full-text search + indexed queries |
| Cold start | Pre-cached theme + deferred platform adapter init |
