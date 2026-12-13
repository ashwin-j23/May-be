import '../../shared/models/unified.dart';
import '../../core/api/backend_api_client.dart';
import 'platform_adapter.dart';
import 'platform_exceptions.dart';

class BackendFallbackAdapter implements PlatformAdapter {
  final BackendApiClient _backend;

  BackendFallbackAdapter() : _backend = BackendApiClient() {
    _backend.initialize();
  }

  @override
  Platform get platform => Platform.unknown;

  @override
  Future<bool> isAuthenticated() async {
    return true;
  }

  @override
  Future<void> logout() async {}

  @override
  Future<UnifiedTrack> getTrackMetadata(String trackId) async {
    throw PlatformException(
      message: 'Backend fallback requires platform context for track metadata',
      code: PlatformErrorCode.invalidInput,
    );
  }

  @override
  Future<List<UnifiedTrack>> search(String query,
      {int limit = 20, int offset = 0}) async {
    final data = await _backend.searchTracks(query, limit: limit);
    final items = data['data'] as List? ?? [];
    return items.map((item) => _normalizeTrack(item)).toList();
  }

  @override
  Future<List<String>> searchSuggestions(String query, {int limit = 5}) async {
    final data = await _backend.searchTracks(query, limit: limit);
    final items = data['data'] as List? ?? [];
    return items
        .map((item) => item['title']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
  }

  @override
  Future<List<UnifiedTrack>> searchTracks(String query,
      {int limit = 20, int offset = 0}) async {
    return search(query, limit: limit, offset: offset);
  }

  @override
  Future<List<UnifiedAlbum>> searchAlbums(String query,
      {int limit = 20, int offset = 0}) async {
    final data = await _backend.searchAlbums(query, limit: limit);
    final items = data['data'] as List? ?? [];
    return items.map((item) => _normalizeAlbum(item)).toList();
  }

  @override
  Future<List<UnifiedArtist>> searchArtists(String query,
      {int limit = 20, int offset = 0}) async {
    final data = await _backend.searchArtists(query, limit: limit);
    final items = data['data'] as List? ?? [];
    return items.map((item) => _normalizeArtist(item)).toList();
  }

  @override
  Future<LibrarySummary> fetchLibrarySummary() async {
    throw PlatformException(
      message:
          'Backend fallback cannot fetch library summary without platform context',
      code: PlatformErrorCode.invalidInput,
    );
  }

  @override
  Future<List<UnifiedPlaylist>> fetchPlaylists(
      {int limit = 50, int offset = 0}) async {
    throw PlatformException(
      message:
          'Backend fallback cannot fetch playlists without platform context',
      code: PlatformErrorCode.invalidInput,
    );
  }

  @override
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId) async {
    throw PlatformException(
      message:
          'Backend fallback cannot fetch playlist tracks without platform context',
      code: PlatformErrorCode.invalidInput,
    );
  }

  @override
  Future<List<UnifiedTrack>> fetchSavedTracks(
      {int limit = 50, int offset = 0}) async {
    throw PlatformException(
      message:
          'Backend fallback cannot fetch saved tracks without platform context',
      code: PlatformErrorCode.invalidInput,
    );
  }

  @override
  Future<List<UnifiedAlbum>> fetchSavedAlbums(
      {int limit = 50, int offset = 0}) async {
    throw PlatformException(
      message:
          'Backend fallback cannot fetch saved albums without platform context',
      code: PlatformErrorCode.invalidInput,
    );
  }

  @override
  Future<List<UnifiedArtist>> fetchFollowedArtists(
      {int limit = 50, int offset = 0}) async {
    throw PlatformException(
      message:
          'Backend fallback cannot fetch followed artists without platform context',
      code: PlatformErrorCode.invalidInput,
    );
  }

  @override
  Future<StreamConfig> getStreamUrl(
      UnifiedTrack track, AudioQuality preferredQuality) async {
    throw PlatformException(
      message: 'Backend fallback cannot stream without platform context',
      code: PlatformErrorCode.invalidInput,
    );
  }

  @override
  Future<AudioFeatures?> getAudioFeatures(String trackId) async {
    return null;
  }

  UnifiedTrack _normalizeTrack(Map<String, dynamic> data) {
    return UnifiedTrack(
      id: data['id']?.toString() ?? '',
      sourceId: data['sourceId']?.toString() ?? '',
      platform: Platform.values.firstWhere(
        (p) => p.name == (data['platform'] ?? 'unknown'),
        orElse: () => Platform.unknown,
      ),
      title: data['title'] ?? '',
      artists: (data['artists'] as List? ?? [])
          .map((a) => UnifiedArtist(
                id: a['id']?.toString() ?? '',
                sourceId: a['sourceId']?.toString() ?? '',
                platform: Platform.values.firstWhere(
                  (p) => p.name == (a['platform'] ?? 'unknown'),
                  orElse: () => Platform.unknown,
                ),
                name: a['name'] ?? '',
                imageUrl: a['imageUrl'],
                genres: List<String>.from(a['genres'] ?? []),
              ))
          .toList(),
      album: _normalizeAlbum(data['album'] ?? {}),
      durationMs: (data['durationMs'] as num? ?? 0).toInt(),
      genres: List<String>.from(data['genres'] ?? []),
      mood: const [],
      colorPalette: null,
      bitrate: (data['bitrate'] as num? ?? 320).toInt(),
      format: AudioFormat.values.firstWhere(
        (f) => f.name == (data['format'] ?? 'mp3'),
        orElse: () => AudioFormat.mp3,
      ),
      streamUrl: data['streamUrl'],
      playCount: (data['playCount'] as num? ?? 0).toInt(),
      lastPlayed: DateTime.tryParse(data['lastPlayed'] ?? '') ?? DateTime.now(),
      isLocal: data['isLocal'] ?? false,
    );
  }

  UnifiedArtist _normalizeArtist(Map<String, dynamic> data) {
    return UnifiedArtist(
      id: data['id']?.toString() ?? '',
      sourceId: data['sourceId']?.toString() ?? '',
      platform: Platform.values.firstWhere(
        (p) => p.name == (data['platform'] ?? 'unknown'),
        orElse: () => Platform.unknown,
      ),
      name: data['name'] ?? '',
      imageUrl: data['imageUrl'],
      genres: List<String>.from(data['genres'] ?? []),
    );
  }

  UnifiedAlbum _normalizeAlbum(Map<String, dynamic> data) {
    return UnifiedAlbum(
      id: data['id']?.toString() ?? '',
      sourceId: data['sourceId']?.toString() ?? '',
      platform: Platform.values.firstWhere(
        (p) => p.name == (data['platform'] ?? 'unknown'),
        orElse: () => Platform.unknown,
      ),
      title: data['title'] ?? '',
      coverUrl: data['coverUrl'] ?? '',
      releaseDate:
          DateTime.tryParse(data['releaseDate'] ?? '') ?? DateTime.now(),
      tracks: (data['tracks'] as List? ?? [])
          .map((t) => _normalizeTrack(t))
          .toList(),
    );
  }

  @override
  Future<List<UnifiedTrack>> fetchRecentlyPlayed() async {
    return [];
  }

  @override
  Future<List<UnifiedTrack>> fetchRecommendations() async {
    return [];
  }
}
