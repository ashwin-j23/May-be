import 'package:dio/dio.dart';
import '../../shared/models/unified.dart';
import '../auth/token_vault.dart';
import 'platform_adapter.dart';

class AppleMusicAdapter implements PlatformAdapter {
  final TokenVault _vault;
  final Dio _dio;
  String? _developerToken;
  String? _userToken;

  AppleMusicAdapter(this._vault)
      : _dio = Dio(BaseOptions(
          baseUrl: 'https://api.music.apple.com/v1',
          headers: {'Content-Type': 'application/json'},
        ));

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
  Future<UnifiedTrack> getTrackMetadata(String trackId) async {
    if (_developerToken == null) throw Exception('Developer token not set');
    await _setTokens();

    final response = await _dio.get('/catalog/us/songs/$trackId');
    final data = response.data['data'] as List? ?? [];
    if (data.isEmpty) throw Exception('Track not found');

    final song = data.first['attributes'];
    return UnifiedTrack(
      id: data.first['id'],
      sourceId: data.first['id'],
      platform: Platform.appleMusic,
      title: song['name'],
      artists: [UnifiedArtist(
        id: song['artistName'],
        sourceId: song['artistName'],
        platform: Platform.appleMusic,
        name: song['artistName'],
        imageUrl: null,
        genres: [],
      )],
      album: UnifiedAlbum(
        id: song['albumName'],
        sourceId: song['albumName'],
        platform: Platform.appleMusic,
        title: song['albumName'],
        coverUrl: song['artwork']?['url']?.replaceAll('{w}x{h}', '300x300') ?? '',
        releaseDate: DateTime.tryParse(song['releaseDate'] ?? '') ?? DateTime.now(),
        tracks: [],
      ),
      durationMs: (song['durationInMillis'] as num? ?? 0).toInt(),
      genres: List<String>.from(song['genreNames'] ?? []),
      mood: [],
      colorPalette: null,
      bitrate: 256,
      format: AudioFormat.aac,
      streamUrl: null,
      playCount: 0,
      lastPlayed: DateTime.now(),
      isLocal: false,
    );
  }

  @override
  Future<List<UnifiedTrack>> searchTracks(String query, {int limit = 20, int offset = 0}) async {
    if (_developerToken == null) throw Exception('Developer token not set');
    await _setTokens();

    final response = await _dio.get('/catalog/us/search', queryParameters: {
      'term': query,
      'types': 'songs',
      'limit': limit,
      'offset': offset,
    });

    final data = response.data['results']?['songs']?['data'] as List? ?? [];
    return data.map((item) {
      final attrs = item['attributes'];
      return UnifiedTrack(
        id: item['id'],
        sourceId: item['id'],
        platform: Platform.appleMusic,
        title: attrs['name'],
        artists: [UnifiedArtist(
          id: attrs['artistName'],
          sourceId: attrs['artistName'],
          platform: Platform.appleMusic,
          name: attrs['artistName'],
          imageUrl: null,
          genres: [],
        )],
        album: UnifiedAlbum(
          id: attrs['albumName'],
          sourceId: attrs['albumName'],
          platform: Platform.appleMusic,
          title: attrs['albumName'],
          coverUrl: attrs['artwork']?['url']?.replaceAll('{w}x{h}', '300x300') ?? '',
          releaseDate: DateTime.tryParse(attrs['releaseDate'] ?? '') ?? DateTime.now(),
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
  Future<List<UnifiedAlbum>> searchAlbums(String query, {int limit = 20, int offset = 0}) async {
    if (_developerToken == null) throw Exception('Developer token not set');
    await _setTokens();

    final response = await _dio.get('/catalog/us/search', queryParameters: {
      'term': query,
      'types': 'albums',
      'limit': limit,
      'offset': offset,
    });

    final data = response.data['results']?['albums']?['data'] as List? ?? [];
    return data.map((item) {
      final attrs = item['attributes'];
      return UnifiedAlbum(
        id: item['id'],
        sourceId: item['id'],
        platform: Platform.appleMusic,
        title: attrs['name'],
        coverUrl: attrs['artwork']?['url']?.replaceAll('{w}x{h}', '300x300') ?? '',
        releaseDate: DateTime.tryParse(attrs['releaseDate'] ?? '') ?? DateTime.now(),
        tracks: [],
      );
    }).toList();
  }

  @override
  Future<List<UnifiedArtist>> searchArtists(String query, {int limit = 20, int offset = 0}) async {
    if (_developerToken == null) throw Exception('Developer token not set');
    await _setTokens();

    final response = await _dio.get('/catalog/us/search', queryParameters: {
      'term': query,
      'types': 'artists',
      'limit': limit,
      'offset': offset,
    });

    final data = response.data['results']?['artists']?['data'] as List? ?? [];
    return data.map((item) {
      final attrs = item['attributes'];
      return UnifiedArtist(
        id: item['id'],
        sourceId: item['id'],
        platform: Platform.appleMusic,
        name: attrs['name'],
        imageUrl: attrs['artwork']?['url']?.replaceAll('{w}x{h}', '300x300'),
        genres: List<String>.from(attrs['genreNames'] ?? []),
      );
    }).toList();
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
  Future<List<UnifiedPlaylist>> fetchPlaylists({int limit = 50, int offset = 0}) async {
    if (_developerToken == null) throw Exception('Developer token not set');
    await _setTokens();

    final response = await _dio.get('/me/library/playlists', queryParameters: {
      'limit': limit,
      'offset': offset,
    });

    final items = response.data['data'] as List? ?? [];
    return items.map((item) => UnifiedPlaylist(
      id: item['id'],
      sourceId: item['id'],
      platform: Platform.appleMusic,
      name: item['attributes']?['name'] ?? '',
      description: item['attributes']?['description']?['standard'],
      coverUrl: item['attributes']?['artwork']?['url']?.replaceAll('{w}x{h}', '300x300') ?? 'https://via.placeholder.com/300',
      trackCount: item['attributes']?['trackCount'] ?? 0,
      isOwner: true,
      collaborative: false,
      lastModified: DateTime.tryParse(item['attributes']?['lastModifiedDate'] ?? '') ?? DateTime.now(),
    )).toList();
  }

  @override
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId) async {
    if (_developerToken == null) throw Exception('Developer token not set');
    await _setTokens();

    final response = await _dio.get('/me/library/playlists/$playlistId/tracks', queryParameters: {
      'limit': 100,
    });

    final items = response.data['data'] as List? ?? [];
    return items.map((item) {
      final attrs = item['attributes'] as Map? ?? {};
      return UnifiedTrack(
        id: item['id'],
        sourceId: item['id'],
        platform: Platform.appleMusic,
        title: attrs['name'] ?? '',
        artists: [UnifiedArtist(
          id: attrs['artistName'] ?? '',
          sourceId: attrs['artistName'] ?? '',
          platform: Platform.appleMusic,
          name: attrs['artistName'] ?? '',
          imageUrl: null,
          genres: [],
        )],
        album: UnifiedAlbum(
          id: attrs['albumName'] ?? '',
          sourceId: attrs['albumName'] ?? '',
          platform: Platform.appleMusic,
          title: attrs['albumName'] ?? '',
          coverUrl: attrs['artwork']?['url']?.replaceAll('{w}x{h}', '300x300') ?? '',
          releaseDate: DateTime.tryParse(attrs['releaseDate'] ?? '') ?? DateTime.now(),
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
  Future<List<UnifiedTrack>> fetchSavedTracks({int limit = 50, int offset = 0}) async {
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
        id: item['id'],
        sourceId: item['id'],
        platform: Platform.appleMusic,
        title: attrs['name'] ?? '',
        artists: [UnifiedArtist(
          id: attrs['artistName'] ?? '',
          sourceId: attrs['artistName'] ?? '',
          platform: Platform.appleMusic,
          name: attrs['artistName'] ?? '',
          imageUrl: null,
          genres: [],
        )],
        album: UnifiedAlbum(
          id: attrs['albumName'] ?? '',
          sourceId: attrs['albumName'] ?? '',
          platform: Platform.appleMusic,
          title: attrs['albumName'] ?? '',
          coverUrl: attrs['artwork']?['url']?.replaceAll('{w}x{h}', '300x300') ?? '',
          releaseDate: DateTime.tryParse(attrs['releaseDate'] ?? '') ?? DateTime.now(),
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
  Future<List<UnifiedAlbum>> fetchSavedAlbums({int limit = 50, int offset = 0}) async {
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
        coverUrl: attrs['artwork']?['url']?.replaceAll('{w}x{h}', '300x300') ?? '',
        releaseDate: DateTime.tryParse(attrs['releaseDate'] ?? '') ?? DateTime.now(),
        tracks: [],
      );
    }).toList();
  }

  @override
  Future<List<UnifiedArtist>> fetchFollowedArtists({int limit = 50, int offset = 0}) async {
    return [];
  }

  @override
  Future<StreamConfig> getStreamUrl(UnifiedTrack track, AudioQuality preferredQuality) async {
    if (_developerToken == null) throw Exception('Developer token not set');
    await _setTokens();

    final response = await _dio.get('/catalog/us/songs/${track.sourceId}');
    final data = response.data['data'] as List? ?? [];
    if (data.isEmpty) throw Exception('No streaming data');

    final attrs = data.first['attributes'];
    final url = attrs['previews']?[0]?['url'] ?? 'applemusic://${track.sourceId}';

    return StreamConfig(
      url: url,
      bitrate: 256,
      format: AudioFormat.aac.name,
      expiresAt: DateTime.now().add(const Duration(hours: 6)),
    );
  }

  @override
  Future<AudioFeatures?> getAudioFeatures(String trackId) async {
    return null;
  }
}
