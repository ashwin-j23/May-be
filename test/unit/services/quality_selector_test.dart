import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/shared/models/unified.dart';
import 'package:maybe/core/audio/quality_selector.dart';

class FakeAdapter implements PlatformAdapter {
  final StreamConfig config;
  FakeAdapter(this.config);

  @override
  Platform get platform => Platform.spotify;

  @override
  Future<bool> isAuthenticated() async => true;

  @override
  Future<void> logout() async {}

  @override
  Future<LibrarySummary> fetchLibrarySummary() async =>
      throw UnimplementedError();

  @override
  Future<List<UnifiedPlaylist>> fetchPlaylists(
          {int limit = 50, int offset = 0}) async =>
      throw UnimplementedError();

  @override
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId) async =>
      throw UnimplementedError();

  @override
  Future<List<UnifiedTrack>> fetchSavedTracks(
          {int limit = 50, int offset = 0}) async =>
      throw UnimplementedError();

  @override
  Future<List<UnifiedAlbum>> fetchSavedAlbums(
          {int limit = 50, int offset = 0}) async =>
      throw UnimplementedError();

  @override
  Future<List<UnifiedArtist>> fetchFollowedArtists(
          {int limit = 50, int offset = 0}) async =>
      throw UnimplementedError();

  @override
  Future<StreamConfig> getStreamUrl(
          UnifiedTrack track, AudioQuality preferredQuality) async =>
      config;

  @override
  Future<AudioFeatures?> getAudioFeatures(String trackId) async => null;
}

void main() {
  group('QualitySelector', () {
    final track = UnifiedTrack(
      id: 'track-1',
      sourceId: 'src-1',
      platform: Platform.spotify,
      title: 'Test Track',
      artists: [],
      album: UnifiedAlbum(
        id: 'a1',
        sourceId: 's1',
        platform: Platform.spotify,
        title: 'Album',
        coverUrl: '',
        releaseDate: DateTime.now(),
      ),
      durationMs: 180000,
      lastPlayed: DateTime.now(),
    );

    test('selectBestStream returns original config when streams is null',
        () async {
      final adapter = FakeAdapter(const StreamConfig(
        url: 'https://example.com/stream.mp3',
        bitrate: 320,
        format: 'mp3',
        expiresAt: DateTime(2025, 1, 1),
      ));

      final result = await QualitySelector.selectBestStream(
        adapter,
        track,
        UserSubscriptionTier.premium,
        AudioQuality.lossless,
      );

      expect(result.url, 'https://example.com/stream.mp3');
      expect(result.bitrate, 320);
    });

    test('selectBestStream returns original config when streams is empty',
        () async {
      final adapter = FakeAdapter(const StreamConfig(
        url: 'https://example.com/stream.mp3',
        bitrate: 320,
        format: 'mp3',
        expiresAt: DateTime(2025, 1, 1),
        streams: [],
      ));

      final result = await QualitySelector.selectBestStream(
        adapter,
        track,
        UserSubscriptionTier.premium,
        AudioQuality.lossless,
      );

      expect(result.url, 'https://example.com/stream.mp3');
    });

    test('selectBestStream filters free tier by bitrate', () async {
      final adapter = FakeAdapter(StreamConfig(
        url: 'https://example.com/stream.mp3',
        bitrate: 320,
        format: 'mp3',
        expiresAt: DateTime(2025, 1, 1),
        streams: [
          const StreamOption(
              url: 'https://example.com/320.mp3', bitrate: 320, format: 'mp3'),
          const StreamOption(
              url: 'https://example.com/160.mp3', bitrate: 160, format: 'mp3'),
          const StreamOption(
              url: 'https://example.com/128.mp3', bitrate: 128, format: 'mp3'),
        ],
      ));

      final result = await QualitySelector.selectBestStream(
        adapter,
        track,
        UserSubscriptionTier.free,
        AudioQuality.high,
      );

      expect(result.bitrate, 160);
      expect(result.url, 'https://example.com/160.mp3');
    });

    test('selectBestStream returns all streams for premium', () async {
      final adapter = FakeAdapter(StreamConfig(
        url: 'https://example.com/stream.mp3',
        bitrate: 320,
        format: 'mp3',
        expiresAt: DateTime(2025, 1, 1),
        streams: [
          const StreamOption(
              url: 'https://example.com/320.mp3', bitrate: 320, format: 'mp3'),
          const StreamOption(
              url: 'https://example.com/160.mp3', bitrate: 160, format: 'mp3'),
        ],
      ));

      final result = await QualitySelector.selectBestStream(
        adapter,
        track,
        UserSubscriptionTier.premium,
        AudioQuality.lossless,
      );

      expect(result.bitrate, 320);
      expect(result.url, 'https://example.com/320.mp3');
    });

    test('selectBestStream sorts by format priority when bitrates match',
        () async {
      final adapter = FakeAdapter(StreamConfig(
        url: 'https://example.com/stream.mp3',
        bitrate: 320,
        format: 'mp3',
        expiresAt: DateTime(2025, 1, 1),
        streams: [
          const StreamOption(
              url: 'https://example.com/aac.mp3', bitrate: 320, format: 'aac'),
          const StreamOption(
              url: 'https://example.com/mp3.mp3', bitrate: 320, format: 'mp3'),
        ],
      ));

      final result = await QualitySelector.selectBestStream(
        adapter,
        track,
        UserSubscriptionTier.premium,
        AudioQuality.lossless,
      );

      expect(result.format, 'mp3');
      expect(result.url, 'https://example.com/mp3.mp3');
    });

    test('selectBestStream returns original when tier filtering yields empty',
        () async {
      final adapter = FakeAdapter(StreamConfig(
        url: 'https://example.com/stream.mp3',
        bitrate: 320,
        format: 'mp3',
        expiresAt: DateTime(2025, 1, 1),
        streams: [
          const StreamOption(
              url: 'https://example.com/320.mp3', bitrate: 320, format: 'mp3'),
        ],
      ));

      final result = await QualitySelector.selectBestStream(
        adapter,
        track,
        UserSubscriptionTier.free,
        AudioQuality.high,
      );

      expect(result.url, 'https://example.com/stream.mp3');
    });
  });

  group('QualitySelector.getPreferredQuality', () {
    test('returns lossless for premium', () {
      expect(QualitySelector.getPreferredQuality(UserSubscriptionTier.premium),
          AudioQuality.lossless);
    });

    test('returns high for free', () {
      expect(QualitySelector.getPreferredQuality(UserSubscriptionTier.free),
          AudioQuality.high);
    });
  });
}
