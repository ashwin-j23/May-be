import 'package:dio/dio.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'package:uuid/uuid.dart';
import '../../shared/models/unified.dart';
import '../../shared/utils/logger.dart';
import '../auth/token_vault.dart';
import 'platform_adapter.dart';

class AppleMusicAdapter implements PlatformAdapter {
  final TokenVault _vault;
  final Dio _dio;
  String? _developerToken;
  String? _userToken;
  final _uuid = const Uuid();

  AppleMusicAdapter(this._vault)
      : _dio = Dio(BaseOptions(
          baseUrl: 'https://api.music.apple.com/v1',
          headers: {'Content-Type': 'application/json'},
        )) {
    _dio.interceptors.add(PrettyDioLogger(
      requestHeader: true,
      requestBody: true,
      responseHeader: false,
      responseBody: false,
      error: true,
      compact: true,
    ));
  }

  @override
  Platform get platform => Platform.appleMusic;

  Future<void> _setTokens() async {
    if (_developerToken != null) {
      _dio.options.headers['Authorization'] = 'Bearer $_developerToken';
    }
    if (_userToken != null) {
      _dio.options.headers['Music-User-Token'] = _userToken!;
    }
  }

  Future<void> setDeveloperToken(String token) async {
    _developerToken = token;
    await _setTokens();
  }

  Future<void> setUserToken(String token) async {
    _userToken = token;
    await _setTokens();
  }

  @override
  Future<bool> isAuthenticated() async {
    final tokens = await _vault.getTokens('apple_music');
    return tokens != null && !tokens.isExpired && _developerToken != null;
  }

  @override
  Future<void> logout() async {
    await _vault.deleteTokens('apple_music');
    _userToken = null;
  }

  @override
  Future<LibrarySummary> fetchLibrarySummary() async {
    if (_developerToken == null) throw Exception('Developer token not set');

    await _setTokens();

    try {
      final playlists = await fetchPlaylists(limit: 1);
      return LibrarySummary(
        platform: Platform.appleMusic,
        totalPlaylists: playlists.length,
        totalTracks: 0,
        totalArtists: 0,
        totalAlbums: 0,
      );
    } catch (e) {
      return LibrarySummary(
        platform: Platform.appleMusic,
        totalPlaylists: 0,
        totalTracks: 0,
        totalArtists: 0,
        totalAlbums: 0,
      );
    }
  }

  @override
  Future<List<UnifiedPlaylist>> fetchPlaylists(
      {int limit = 50, int offset = 0}) async {
    if (_developerToken == null) throw Exception('Developer token not set');

    await _setTokens();

    final response = await _dio.get('/me/library/playlists', queryParameters: {
      'limit': limit,
      'offset': offset,
    });

    final items = response.data['data'] as List? ?? [];
    return items
        .map((item) => UnifiedPlaylist(
              id: item['id'],
              sourceId: item['id'],
              platform: Platform.appleMusic,
              name: item['attributes']?['name'] ?? '',
              description: item['attributes']?['description']?['standard'],
              coverUrl: item['attributes']?['artwork']?['url']
                      ?.replaceAll('{w}x{h}', '300x300') ??
                  'https://via.placeholder.com/300',
              trackCount: item['attributes']?['trackCount'] ?? 0,
              isOwner: true,
              collaborative: false,
              lastModified: DateTime.tryParse(
                      item['attributes']?['lastModifiedDate'] ?? '') ??
                  DateTime.now(),
            ))
        .toList();
  }

  @override
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId) async {
    if (_developerToken == null) throw Exception('Developer token not set');

    await _setTokens();

    final response = await _dio
        .get('/me/library/playlists/$playlistId/tracks', queryParameters: {
      'limit': 100,
    });

    final items = response.data['data'] as List? ?? [];
    return items.map((item) {
      final attrs = item['attributes'] as Map? ?? {};
      return UnifiedTrack(
        id: _uuid.v4(),
        sourceId: item['id'],
        platform: Platform.appleMusic,
        title: attrs['name'] ?? '',
        artists: [
          UnifiedArtist(
            id: attrs['artistName'] ?? '',
            sourceId: attrs['artistName'] ?? '',
            platform: Platform.appleMusic,
            name: attrs['artistName'] ?? '',
            imageUrl: null,
            genres: [],
          )
        ],
        album: UnifiedAlbum(
          id: attrs['albumName'] ?? '',
          sourceId: attrs['albumName'] ?? '',
          platform: Platform.appleMusic,
          title: attrs['albumName'] ?? '',
          coverUrl:
              attrs['artwork']?['url']?.replaceAll('{w}x{h}', '300x300') ?? '',
          releaseDate:
              DateTime.tryParse(attrs['releaseDate'] ?? '') ?? DateTime.now(),
          tracks: [],
        ),
        durationMs: (attrs['durationInMillis'] as num? ?? 0).toInt(),
        genres: List<String>.from(attrs['genreNames'] ?? []),
        mood: [],
        colorPalette: null,
        bitrate: 256,
        format: AudioFormat.aac,
        streamUrl: null,
        playCount: 0,
        lastPlayed: DateTime.now(),
        isLocal: false,
      );
    }).toList();
  }

  @override
  Future<List<UnifiedTrack>> fetchSavedTracks(
      {int limit = 50, int offset = 0}) async {
    if (_developerToken == null) throw Exception('Developer token not set');

    await _setTokens();

    final response = await _dio.get('/me/library/songs', queryParameters: {
      'limit': limit,
      'offset': offset,
    });

    final items = response.data['data'] as List? ?? [];
    return items.map((item) {
      final attrs = item['attributes'] as Map? ?? {};
      return UnifiedTrack(
        id: _uuid.v4(),
        sourceId: item['id'],
        platform: Platform.appleMusic,
        title: attrs['name'] ?? '',
        artists: [
          UnifiedArtist(
            id: attrs['artistName'] ?? '',
            sourceId: attrs['artistName'] ?? '',
            platform: Platform.appleMusic,
            name: attrs['artistName'] ?? '',
            imageUrl: null,
            genres: [],
          )
        ],
        album: UnifiedAlbum(
          id: attrs['albumName'] ?? '',
          sourceId: attrs['albumName'] ?? '',
          platform: Platform.appleMusic,
          title: attrs['albumName'] ?? '',
          coverUrl:
              attrs['artwork']?['url']?.replaceAll('{w}x{h}', '300x300') ?? '',
          releaseDate:
              DateTime.tryParse(attrs['releaseDate'] ?? '') ?? DateTime.now(),
          tracks: [],
        ),
        durationMs: (attrs['durationInMillis'] as num? ?? 0).toInt(),
        genres: List<String>.from(attrs['genreNames'] ?? []),
        mood: [],
        colorPalette: null,
        bitrate: 256,
        format: AudioFormat.aac,
        streamUrl: null,
        playCount: 0,
        lastPlayed: DateTime.now(),
        isLocal: false,
      );
    }).toList();
  }

  @override
  Future<List<UnifiedAlbum>> fetchSavedAlbums(
      {int limit = 50, int offset = 0}) async {
    if (_developerToken == null) throw Exception('Developer token not set');

    await _setTokens();

    final response = await _dio.get('/me/library/albums', queryParameters: {
      'limit': limit,
      'offset': offset,
    });

    final items = response.data['data'] as List? ?? [];
    return items.map((item) {
      final attrs = item['attributes'] as Map? ?? {};
      return UnifiedAlbum(
        id: item['id'],
        sourceId: item['id'],
        platform: Platform.appleMusic,
        title: attrs['name'] ?? '',
        coverUrl:
            attrs['artwork']?['url']?.replaceAll('{w}x{h}', '300x300') ?? '',
        releaseDate:
            DateTime.tryParse(attrs['releaseDate'] ?? '') ?? DateTime.now(),
        tracks: [],
      );
    }).toList();
  }

  @override
  Future<List<UnifiedArtist>> fetchFollowedArtists(
      {int limit = 50, int offset = 0}) async {
    return [];
  }

  @override
  Future<StreamConfig> getStreamUrl(
      UnifiedTrack track, AudioQuality preferredQuality) async {
    if (_developerToken == null) throw Exception('Developer token not set');

    // Apple Music uses MusicKit for playback, not direct URLs
    // Return a placeholder that will be handled by MusicKit on each platform
    return StreamConfig(
      url: 'applemusic://${track.sourceId}',
      bitrate: 256,
      format: AudioFormat.aac.name,
      expiresAt: DateTime.now().add(const Duration(hours: 6)),
    );
  }

  @override
  Future<AudioFeatures?> getAudioFeatures(String trackId) async {
    return null;
  }

  @override
  Future<List<UnifiedTrack>> search(String query,
      {int limit = 20, int offset = 0}) async {
    if (_developerToken == null) throw Exception('Developer token not set');

    await _setTokens();

    final response = await _dio.get('/catalog/us/search', queryParameters: {
      'term': query,
      'types': 'songs',
      'limit': limit,
      'offset': offset,
    });

    final tracks = <UnifiedTrack>[];
    final data = response.data['results']?['songs']?['data'] as List? ?? [];

    for (final item in data) {
      final attrs = item['attributes'] as Map? ?? {};
      final artwork = attrs['artwork'] as Map? ?? {};

      tracks.add(UnifiedTrack(
        id: _uuid.v4(),
        sourceId: item['id'],
        platform: Platform.appleMusic,
        title: attrs['name'] ?? '',
        artists: [
          UnifiedArtist(
            id: attrs['artistName'] ?? '',
            sourceId: attrs['artistName'] ?? '',
            platform: Platform.appleMusic,
            name: attrs['artistName'] ?? '',
            imageUrl: null,
            genres: [],
          )
        ],
        album: UnifiedAlbum(
          id: attrs['albumName'] ?? '',
          sourceId: attrs['albumName'] ?? '',
          platform: Platform.appleMusic,
          title: attrs['albumName'] ?? '',
          coverUrl: artwork['url']?.replaceAll('{w}x{h}', '300x300') ?? '',
          releaseDate:
              DateTime.tryParse(attrs['releaseDate'] ?? '') ?? DateTime.now(),
          tracks: [],
        ),
        durationMs: (attrs['durationInMillis'] as num? ?? 0).toInt(),
        genres: List<String>.from(attrs['genreNames'] ?? []),
        mood: [],
        colorPalette: null,
        bitrate: 256,
        format: AudioFormat.aac,
        streamUrl: null,
        playCount: 0,
        lastPlayed: DateTime.now(),
        isLocal: false,
      ));
    }

    return tracks;
  }

  @override
  Future<List<String>> searchSuggestions(String query, {int limit = 5}) async {
    if (_developerToken == null) return [];

    await _setTokens();

    try {
      final response = await _dio.get('/catalog/us/search', queryParameters: {
        'term': query,
        'types': 'songs',
        'limit': limit,
      });

      final data = response.data['results']?['songs']?['data'] as List? ?? [];
      return data
          .map<String>((item) {
            final attrs = item['attributes'] as Map? ?? {};
            return attrs['name'] as String? ?? '';
          })
          .where((name) => name.isNotEmpty)
          .toList();
    } catch (e) {
      AppLogger.w('AppleMusicAdapter', 'Failed to fetch suggestions: $e');
      return [];
    }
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
