import 'package:maybe/core/platform/platform_adapter.dart';
import 'package:maybe/shared/models/unified.dart';

/// In-memory [PlatformAdapter] for tests. Returns whatever it was given and
/// records calls that change state, so tests never touch the network or
/// platform channels.
class FakePlatformAdapter implements PlatformAdapter {
  FakePlatformAdapter({
    this.platform = Platform.spotify,
    this.streamConfig,
    this.playlists = const [],
    this.savedTracks = const [],
    this.searchResults = const [],
    this.suggestions = const [],
    this.throwOnSearch = false,
  });

  @override
  final Platform platform;
  final StreamConfig? streamConfig;
  final List<UnifiedPlaylist> playlists;
  final List<UnifiedTrack> savedTracks;
  final List<UnifiedTrack> searchResults;
  final List<String> suggestions;
  final bool throwOnSearch;

  int logoutCalls = 0;

  @override
  Future<bool> isAuthenticated() async => true;

  @override
  Future<void> logout() async => logoutCalls++;

  @override
  Future<LibrarySummary> fetchLibrarySummary() async => LibrarySummary(
        platform: platform,
        totalPlaylists: playlists.length,
        totalTracks: savedTracks.length,
        totalArtists: 0,
        totalAlbums: 0,
      );

  @override
  Future<List<UnifiedPlaylist>> fetchPlaylists(
          {int limit = 50, int offset = 0}) async =>
      playlists;

  @override
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId) async =>
      const [];

  @override
  Future<List<UnifiedTrack>> fetchSavedTracks(
          {int limit = 50, int offset = 0}) async =>
      savedTracks;

  @override
  Future<List<UnifiedAlbum>> fetchSavedAlbums(
          {int limit = 50, int offset = 0}) async =>
      const [];

  @override
  Future<List<UnifiedArtist>> fetchFollowedArtists(
          {int limit = 50, int offset = 0}) async =>
      const [];

  @override
  Future<StreamConfig> getStreamUrl(
      UnifiedTrack track, AudioQuality preferredQuality) async {
    final config = streamConfig;
    if (config == null) throw StateError('no stream configured');
    return config;
  }

  @override
  Future<AudioFeatures?> getAudioFeatures(String trackId) async => null;

  @override
  Future<List<UnifiedTrack>> search(String query,
      {int limit = 20, int offset = 0}) async {
    if (throwOnSearch) throw StateError('search failed');
    return searchResults.take(limit).toList();
  }

  @override
  Future<List<String>> searchSuggestions(String query, {int limit = 5}) async =>
      suggestions;

  @override
  Future<List<UnifiedTrack>> fetchRecentlyPlayed() async => const [];

  @override
  Future<List<UnifiedTrack>> fetchRecommendations() async => const [];
}

UnifiedTrack fakeTrack({
  String id = 'track-1',
  Platform platform = Platform.spotify,
  String title = 'Test Track',
  String? streamUrl,
}) {
  return UnifiedTrack(
    id: id,
    sourceId: 'src-$id',
    platform: platform,
    title: title,
    artists: [
      UnifiedArtist(
        id: 'artist-$id',
        sourceId: 'artist-$id',
        platform: platform,
        name: 'Test Artist',
      ),
    ],
    album: UnifiedAlbum(
      id: 'album-$id',
      sourceId: 'album-$id',
      platform: platform,
      title: 'Test Album',
      coverUrl: '',
      releaseDate: DateTime(2024, 1, 1),
    ),
    durationMs: 180000,
    streamUrl: streamUrl,
    lastPlayed: DateTime(2024, 1, 1),
  );
}
