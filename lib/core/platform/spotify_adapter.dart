import 'package:dio/dio.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'package:flutter/foundation.dart';
import '../../shared/models/unified.dart';
import '../../shared/utils/metadata_normalizer.dart';
import '../../shared/utils/logger.dart';
import '../auth/token_vault.dart';
import 'platform_adapter.dart';

class SpotifyAdapter implements PlatformAdapter {
  final TokenVault _vault;
  final Dio _dio;

  SpotifyAdapter(this._vault)
      : _dio = Dio(BaseOptions(
          baseUrl: 'https://api.spotify.com/v1',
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

  String get _appPlatform {
    final platform = defaultTargetPlatform;
    if (kIsWeb) return 'Web';
    switch (platform) {
      case TargetPlatform.android:
        return 'Android';
      case TargetPlatform.iOS:
        return 'iOS';
      case TargetPlatform.macOS:
        return 'macOS';
      case TargetPlatform.windows:
        return 'Windows';
      case TargetPlatform.linux:
        return 'Linux';
      default:
        return 'Unknown';
    }
  }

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
  Future<LibrarySummary> fetchLibrarySummary() async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final playlistsResponse =
        await _dio.get('/me/playlists', queryParameters: {'limit': 1});
    final totalPlaylists = playlistsResponse.data['total'] ?? 0;

    final savedTracksResponse =
        await _dio.get('/me/tracks', queryParameters: {'limit': 1});
    final totalTracks = savedTracksResponse.data['total'] ?? 0;

    final savedAlbumsResponse =
        await _dio.get('/me/albums', queryParameters: {'limit': 1});
    final totalAlbums = savedAlbumsResponse.data['total'] ?? 0;

    final artistsResponse = await _dio
        .get('/me/following', queryParameters: {'type': 'artist', 'limit': 1});
    final totalArtists = artistsResponse.data['artists']?['total'] ?? 0;

    return LibrarySummary(
      platform: Platform.spotify,
      totalPlaylists: totalPlaylists,
      totalTracks: totalTracks,
      totalAlbums: totalAlbums,
      totalArtists: totalArtists,
    );
  }

  @override
  Future<List<UnifiedPlaylist>> fetchPlaylists(
      {int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response = await _dio.get('/me/playlists', queryParameters: {
      'limit': limit,
      'offset': offset,
    });

    final items = response.data['items'] as List;
    return items
        .map((item) => UnifiedPlaylist(
              id: item['id'],
              sourceId: item['id'],
              platform: Platform.spotify,
              name: item['name'],
              description: item['description'],
              coverUrl: item['images']?.isNotEmpty == true
                  ? item['images'][0]['url']
                  : 'https://via.placeholder.com/300',
              trackCount: item['tracks']['total'],
              isOwner: item['owner']['id'] == 'me',
              collaborative: item['collaborative'] ?? false,
              lastModified: DateTime.now(),
            ))
        .toList();
  }

  @override
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final tracks = <UnifiedTrack>[];
    var offset = 0;
    var hasMore = true;

    while (hasMore) {
      final response =
          await _dio.get('/playlists/$playlistId/tracks', queryParameters: {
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
  Future<List<UnifiedTrack>> fetchSavedTracks(
      {int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response = await _dio.get('/me/tracks', queryParameters: {
      'limit': limit,
      'offset': offset,
    });

    final items = response.data['items'] as List;
    return items
        .map((item) => MetadataNormalizer.normalizeSpotifyTrack(item['track']))
        .toList();
  }

  @override
  Future<List<UnifiedAlbum>> fetchSavedAlbums(
      {int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw Exception('Not authenticated');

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
        coverUrl: album['images']?.isNotEmpty == true
            ? album['images'][0]['url']
            : 'https://via.placeholder.com/300',
        releaseDate: DateTime.tryParse(album['release_date']) ?? DateTime.now(),
        tracks: (album['tracks']['items'] as List)
            .map((t) => MetadataNormalizer.normalizeSpotifyTrack(t))
            .toList(),
      );
    }).toList();
  }

  @override
  Future<List<UnifiedArtist>> fetchFollowedArtists(
      {int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response = await _dio.get('/me/following', queryParameters: {
      'type': 'artist',
      'limit': limit,
      'after': offset > 0 ? 'offset_$offset' : null,
    });

    final artists = response.data['artists']['items'] as List;
    return artists
        .map((artist) => UnifiedArtist(
              id: artist['id'],
              sourceId: artist['id'],
              platform: Platform.spotify,
              name: artist['name'],
              imageUrl: artist['images']?.isNotEmpty == true
                  ? artist['images'][0]['url']
                  : null,
              genres: List<String>.from(artist['genres'] ?? []),
            ))
        .toList();
  }

  @override
  Future<StreamConfig> getStreamUrl(
      UnifiedTrack track, AudioQuality preferredQuality) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw Exception('Not authenticated');

    // Try spclient endpoint first (higher quality)
    final spclientUrl =
        'https://spclient.wg.spotify.com/playback/v1/track/${track.sourceId}?format=mp3';

    try {
      final response = await _dio.get(
        spclientUrl,
        options: Options(headers: {
          'Authorization': 'Bearer ${tokens.accessToken}',
          'App-Platform': _appPlatform,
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
      // Fall through to Web API fallback
    }

    // Fallback: Web API external URL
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

  @override
  Future<List<UnifiedTrack>> search(String query,
      {int limit = 20, int offset = 0}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response = await _dio.get('/search', queryParameters: {
      'q': query,
      'type': 'track',
      'limit': limit,
      'offset': offset,
    });

    final items = response.data['tracks']?['items'] as List? ?? [];
    return items
        .map((item) => MetadataNormalizer.normalizeSpotifyTrack(item))
        .toList();
  }

  @override
  Future<List<String>> searchSuggestions(String query, {int limit = 5}) async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) return [];

    await _setAccessToken(tokens.accessToken);

    try {
      final response = await _dio.get('/search', queryParameters: {
        'q': query,
        'type': 'track',
        'limit': limit,
      });

      final items = response.data['tracks']?['items'] as List? ?? [];
      return items.map<String>((item) => item['name'] as String).toList();
    } catch (e) {
      AppLogger.w('SpotifyAdapter', 'Failed to fetch suggestions: $e');
      return [];
    }
  }

  @override
  Future<List<UnifiedTrack>> fetchRecentlyPlayed() async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response =
        await _dio.get('/me/player/recently-played', queryParameters: {
      'limit': 20,
    });

    final items = response.data['items'] as List;
    return items
        .map((item) => MetadataNormalizer.normalizeSpotifyTrack(item['track']))
        .toList();
  }

  @override
  Future<List<UnifiedTrack>> fetchRecommendations() async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response = await _dio.get('/recommendations', queryParameters: {
      'limit': 20,
      'seed_genres': 'pop',
    });

    final tracks = response.data['tracks'] as List;
    return tracks
        .map((track) => MetadataNormalizer.normalizeSpotifyTrack(track))
        .toList();
  }
}
