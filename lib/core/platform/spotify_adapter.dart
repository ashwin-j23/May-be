import 'package:dio/dio.dart';
import '../../shared/models/unified.dart';
import '../../shared/utils/metadata_normalizer.dart';
import '../auth/token_vault.dart';
import 'platform_adapter.dart';
import 'platform_exceptions.dart';

class SpotifyAdapter implements PlatformAdapter {
  final TokenVault _vault;
  final Dio _dio;

  SpotifyAdapter(this._vault)
      : _dio = Dio(BaseOptions(
          baseUrl: 'https://api.spotify.com/v1',
          headers: {'Content-Type': 'application/json'},
        ));

  @override
  Platform get platform => Platform.spotify;

  Future<void> _setAccessToken(String token) async {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  @override
  Future<bool> isAuthenticated() async {
    final tokens = await _vault.getTokens('spotify');
    return tokens != null && !tokens.isExpired;
  }

  @override
  Future<void> logout() async {
    await _vault.deleteTokens('spotify');
  }

  @override
  Future<UnifiedTrack> getTrackMetadata(String trackId) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw PlatformException(
      message: 'Not authenticated with Spotify',
      code: PlatformErrorCode.notAuthenticated,
    );
    await _setAccessToken(tokens.accessToken);
    final response = await _dio.get('/tracks/$trackId');
    return MetadataNormalizer.normalizeSpotifyTrack(response.data);
  }

  @override
  Future<List<UnifiedTrack>> searchTracks(String query, {int limit = 20, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw PlatformException(
      message: 'Not authenticated with Spotify',
      code: PlatformErrorCode.notAuthenticated,
    );
    await _setAccessToken(tokens.accessToken);
    final response = await _dio.get('/search', queryParameters: {
      'q': query,
      'type': 'track',
      'limit': limit,
      'offset': offset,
    });
    final items = response.data['tracks']['items'] as List;
    return items.map((item) => MetadataNormalizer.normalizeSpotifyTrack(item)).toList();
  }

  @override
  Future<List<UnifiedAlbum>> searchAlbums(String query, {int limit = 20, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw PlatformException(
      message: 'Not authenticated with Spotify',
      code: PlatformErrorCode.notAuthenticated,
    );
    await _setAccessToken(tokens.accessToken);
    final response = await _dio.get('/search', queryParameters: {
      'q': query,
      'type': 'album',
      'limit': limit,
      'offset': offset,
    });
    final items = response.data['albums']['items'] as List;
    return items.map((item) => UnifiedAlbum(
      id: item['id'],
      sourceId: item['id'],
      platform: Platform.spotify,
      title: item['name'],
      coverUrl: item['images']?.isNotEmpty == true ? item['images'][0]['url'] : '',
      releaseDate: DateTime.tryParse(item['release_date']) ?? DateTime.now(),
      tracks: [],
    )).toList();
  }

  @override
  Future<List<UnifiedArtist>> searchArtists(String query, {int limit = 20, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw PlatformException(
      message: 'Not authenticated with Spotify',
      code: PlatformErrorCode.notAuthenticated,
    );
    await _setAccessToken(tokens.accessToken);
    final response = await _dio.get('/search', queryParameters: {
      'q': query,
      'type': 'artist',
      'limit': limit,
      'offset': offset,
    });
    final items = response.data['artists']['items'] as List;
    return items.map((item) => UnifiedArtist(
      id: item['id'],
      sourceId: item['id'],
      platform: Platform.spotify,
      name: item['name'],
      imageUrl: item['images']?.isNotEmpty == true ? item['images'][0]['url'] : null,
      genres: List<String>.from(item['genres'] ?? []),
    )).toList();
  }

  @override
  Future<LibrarySummary> fetchLibrarySummary() async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw PlatformException(
      message: 'Not authenticated with Spotify',
      code: PlatformErrorCode.notAuthenticated,
    );
    await _setAccessToken(tokens.accessToken);
    final playlists = await fetchPlaylists(limit: 1);
    final savedTracks = await _dio.get('/me/tracks', queryParameters: {'limit': 1});
    final savedAlbums = await _dio.get('/me/albums', queryParameters: {'limit': 1});
    final followedArtists = await _dio.get('/me/following', queryParameters: {
      'type': 'artist',
      'limit': 1,
    });
    return LibrarySummary(
      platform: Platform.spotify,
      totalPlaylists: playlists.length,
      totalTracks: savedTracks.data['total'] as int? ?? 0,
      totalArtists: followedArtists.data['artists']['total'] as int? ?? 0,
      totalAlbums: savedAlbums.data['total'] as int? ?? 0,
    );
  }

  @override
  Future<List<UnifiedPlaylist>> fetchPlaylists({int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw PlatformException(
      message: 'Not authenticated with Spotify',
      code: PlatformErrorCode.notAuthenticated,
    );
    await _setAccessToken(tokens.accessToken);
    final response = await _dio.get('/me/playlists', queryParameters: {
      'limit': limit,
      'offset': offset,
    });
    final items = response.data['items'] as List;
    return items.map((item) => UnifiedPlaylist(
      id: item['id'],
      sourceId: item['id'],
      platform: Platform.spotify,
      name: item['name'],
      description: item['description'],
      coverUrl: item['images']?.isNotEmpty == true ? item['images'][0]['url'] : 'https://via.placeholder.com/300',
      trackCount: item['tracks']['total'],
      isOwner: item['owner']['id'] == 'me',
      collaborative: item['collaborative'] ?? false,
      lastModified: DateTime.now(),
    )).toList();
  }

  @override
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw PlatformException(
      message: 'Not authenticated with Spotify',
      code: PlatformErrorCode.notAuthenticated,
    );
    await _setAccessToken(tokens.accessToken);
    final tracks = <UnifiedTrack>[];
    var offset = 0;
    var hasMore = true;
    while (hasMore) {
      final response = await _dio.get('/playlists/$playlistId/tracks', queryParameters: {
        'limit': 100,
        'offset': offset,
      });
      final items = response.data['items'] as List;
      for (final item in items) {
        if (item['track'] != null) {
          tracks.add(MetadataNormalizer.normalizeSpotifyTrack(item['track']));
        }
      }
      hasMore = response.data['next'] != null;
      offset += 100;
    }
    return tracks;
  }

  @override
  Future<List<UnifiedTrack>> fetchSavedTracks({int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw PlatformException(
      message: 'Not authenticated with Spotify',
      code: PlatformErrorCode.notAuthenticated,
    );
    await _setAccessToken(tokens.accessToken);
    final response = await _dio.get('/me/tracks', queryParameters: {
      'limit': limit,
      'offset': offset,
    });
    final items = response.data['items'] as List;
    return items.map((item) => MetadataNormalizer.normalizeSpotifyTrack(item['track'])).toList();
  }

  @override
  Future<List<UnifiedAlbum>> fetchSavedAlbums({int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw PlatformException(
      message: 'Not authenticated with Spotify',
      code: PlatformErrorCode.notAuthenticated,
    );
    await _setAccessToken(tokens.accessToken);
    final response = await _dio.get('/me/albums', queryParameters: {
      'limit': limit,
      'offset': offset,
    });
    final items = response.data['items'] as List;
    return items.map((item) {
      final album = item['album'];
      return UnifiedAlbum(
        id: album['id'],
        sourceId: album['id'],
        platform: Platform.spotify,
        title: album['name'],
        coverUrl: album['images']?.isNotEmpty == true ? album['images'][0]['url'] : 'https://via.placeholder.com/300',
        releaseDate: DateTime.tryParse(album['release_date']) ?? DateTime.now(),
        tracks: (album['tracks']['items'] as List)
            .map((t) => MetadataNormalizer.normalizeSpotifyTrack(t))
            .toList(),
      );
    }).toList();
  }

  @override
  Future<List<UnifiedArtist>> fetchFollowedArtists({int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw PlatformException(
      message: 'Not authenticated with Spotify',
      code: PlatformErrorCode.notAuthenticated,
    );
    await _setAccessToken(tokens.accessToken);
    final response = await _dio.get('/me/following', queryParameters: {
      'type': 'artist',
      'limit': limit,
      'after': offset > 0 ? 'offset_$offset' : null,
    });
    final artists = response.data['artists']['items'] as List;
    return artists.map((artist) => UnifiedArtist(
      id: artist['id'],
      sourceId: artist['id'],
      platform: Platform.spotify,
      name: artist['name'],
      imageUrl: artist['images']?.isNotEmpty == true ? artist['images'][0]['url'] : null,
      genres: List<String>.from(artist['genres'] ?? []),
    )).toList();
  }

  @override
  Future<StreamConfig> getStreamUrl(UnifiedTrack track, AudioQuality preferredQuality) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw PlatformException(
      message: 'Not authenticated with Spotify',
      code: PlatformErrorCode.notAuthenticated,
    );
    await _setAccessToken(tokens.accessToken);
    final spclientUrl = 'https://spclient.wg.spotify.com/playback/v1/track/${track.sourceId}?format=mp3';
    try {
      final response = await _dio.get(
        spclientUrl,
        options: Options(headers: {
          'Authorization': 'Bearer ${tokens.accessToken}',
          'App-Platform': 'iOS',
        }),
      );
      final cdnUrls = response.data['cdn_urls'] as List?;
      if (cdnUrls != null && cdnUrls.isNotEmpty) {
        return StreamConfig(
          url: cdnUrls.first as String,
          bitrate: 320,
          format: AudioFormat.mp3.name,
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        );
      }
    } catch (_) {
      // fall through
    }
    final response = await _dio.get(
      '/tracks/${track.sourceId}',
      options: Options(headers: {'App-Platform': 'iOS'}),
    );
    final streamUrl = response.data['external_urls']?['spotify'] ??
        'https://open.spotify.com/track/${track.sourceId}';
    return StreamConfig(
      url: streamUrl,
      bitrate: 320,
      format: AudioFormat.mp3.name,
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    );
  }

  @override
  Future<AudioFeatures?> getAudioFeatures(String trackId) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) return null;
    await _setAccessToken(tokens.accessToken);
    try {
      final response = await _dio.get('/audio-features/$trackId');
      return AudioFeatures(
        danceability: (response.data['danceability'] as num).toDouble(),
        energy: (response.data['energy'] as num).toDouble(),
        valence: (response.data['valence'] as num).toDouble(),
        acousticness: (response.data['acousticness'] as num).toDouble(),
        tempo: (response.data['tempo'] as num).toDouble(),
      );
    } catch (e) {
      return null;
    }
  }
}
