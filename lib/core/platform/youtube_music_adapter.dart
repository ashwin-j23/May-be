import 'package:dio/dio.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart';
import '../../shared/models/unified.dart';
import '../../shared/utils/metadata_normalizer.dart';
import '../../shared/utils/logger.dart';
import '../auth/token_vault.dart';
import 'platform_adapter.dart';

class YouTubeMusicAdapter implements PlatformAdapter {
  final TokenVault _vault;
  final Dio _dio;
  final _uuid = const Uuid();

  YouTubeMusicAdapter(this._vault)
      : _dio = Dio(BaseOptions(
          baseUrl: 'https://music.youtube.com/youtubei/v1',
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': _userAgent,
          },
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

  static String get _userAgent {
    final platform = defaultTargetPlatform;
    if (kIsWeb) {
      return 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';
    }
    switch (platform) {
      case TargetPlatform.android:
        return 'Mozilla/5.0 (Linux; Android 10; SM-G973F) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';
      case TargetPlatform.iOS:
        return 'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Mobile/15E148 Safari/604.1';
      case TargetPlatform.macOS:
        return 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';
      case TargetPlatform.windows:
        return 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';
      case TargetPlatform.linux:
        return 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';
      default:
        return 'Mozilla/5.0 (compatible; May~be/1.0)';
    }
  }

  @override
  Platform get platform => Platform.youtubeMusic;

  Future<void> _setAccessToken(String token) async {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  @override
  Future<bool> isAuthenticated() async {
    final tokens = await _vault.getTokens('youtube_music');
    return tokens != null && !tokens.isExpired;
  }

  @override
  Future<void> logout() async {
    await _vault.deleteTokens('youtube_music');
  }

  @override
  Future<LibrarySummary> fetchLibrarySummary() async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final playlists = await fetchPlaylists(limit: 1);
    return LibrarySummary(
      platform: Platform.youtubeMusic,
      totalPlaylists: playlists.length,
      totalTracks: 0,
      totalArtists: 0,
      totalAlbums: 0,
    );
  }

  @override
  Future<List<UnifiedPlaylist>> fetchPlaylists(
      {int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/browse', data: {
      'context': _getContext(),
      'browseId': 'FEmusic_playlists_library',
    });

    final contents = response.data['contents']
            ?['singleColumnBrowseResultsRenderer']?['tabs']?[0]?['tabRenderer']
        ?['content']?['sectionListRenderer']?['contents'];
    if (contents == null) return [];

    final playlists = <UnifiedPlaylist>[];
    for (final section in contents) {
      final items = section['musicPlaylistShelfRenderer']?['contents'] ??
          section['musicShelfRenderer']?['contents'] ??
          [];
      for (final item in items) {
        final playlistData =
            item['musicPlaylistRenderer'] ?? item['musicTwoRowItemRenderer'];
        if (playlistData == null) continue;

        playlists.add(UnifiedPlaylist(
          id: playlistData['playlistId'] ?? '',
          sourceId: playlistData['playlistId'] ?? '',
          platform: Platform.youtubeMusic,
          name: playlistData['title']?['simpleText'] ??
              playlistData['title']?['runs']?[0]?['text'] ??
              '',
          description: playlistData['description']?['simpleText'],
          coverUrl: playlistData['thumbnails']?[0]?['url'] ??
              'https://via.placeholder.com/300',
          trackCount: int.tryParse(
                  playlistData['itemCount']?.replaceAll(',', '') ?? '0') ??
              0,
          isOwner: true,
          collaborative: false,
          lastModified: DateTime.now(),
        ));
      }
    }

    return playlists;
  }

  @override
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/browse', data: {
      'context': _getContext(),
      'browseId': 'VL$playlistId',
    });

    final contents = response.data['contents']
            ?['singleColumnBrowseResultsRenderer']?['tabs']?[0]?['tabRenderer']
        ?['content']?['sectionListRenderer']?['contents'];
    if (contents == null) return [];

    final tracks = <UnifiedTrack>[];
    for (final section in contents) {
      final items = section['musicPlaylistShelfRenderer']?['contents'] ??
          section['musicShelfRenderer']?['contents'] ??
          [];
      for (final item in items) {
        final trackData =
            item['musicPlaylistRenderer'] ?? item['musicTwoRowItemRenderer'];
        if (trackData == null) continue;

        tracks.add(MetadataNormalizer.normalizeYTMResponse({
          'videoDetails': {
            'videoId': trackData['videoId'] ?? '',
            'title': trackData['title']?['simpleText'] ??
                trackData['title']?['runs']?[0]?['text'] ??
                '',
            'author': trackData['artist']?['simpleText'] ??
                trackData['artist']?['runs']?[0]?['text'] ??
                '',
            'channelId': trackData['artistId'] ?? '',
            'lengthSeconds': trackData['duration']?['simpleText'] ?? '0',
            'thumbnail': trackData['thumbnails'] ?? [],
          }
        }));
      }
    }

    return tracks;
  }

  @override
  Future<List<UnifiedTrack>> fetchSavedTracks(
      {int limit = 50, int offset = 0}) async {
    return [];
  }

  @override
  Future<List<UnifiedAlbum>> fetchSavedAlbums(
      {int limit = 50, int offset = 0}) async {
    return [];
  }

  @override
  Future<List<UnifiedArtist>> fetchFollowedArtists(
      {int limit = 50, int offset = 0}) async {
    return [];
  }

  @override
  Future<StreamConfig> getStreamUrl(
      UnifiedTrack track, AudioQuality preferredQuality) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/player', data: {
      'videoId': track.sourceId,
      'context': _getContext(),
    });

    final formats = response.data['streamingData']?['formats'] as List? ??
        response.data['streamingData']?['adaptiveFormats'] as List? ??
        [];

    final audioFormats = formats
        .where((f) => f['mimeType']?.toString().startsWith('audio/') == true)
        .where(
            (f) => f['audioQuality'] == 'HIGH' || f['audioQuality'] == 'MEDIUM')
        .toList();

    audioFormats.sort(
        (a, b) => (b['bitrate'] as int? ?? 0) - (a['bitrate'] as int? ?? 0));

    if (audioFormats.isNotEmpty) {
      final best = audioFormats.first;
      return StreamConfig(
        url: best['url'] as String,
        bitrate: best['bitrate'] as int? ?? 256,
        format: best['mimeType']?.toString().contains('mp4') == true
            ? AudioFormat.mp4.name
            : AudioFormat.aac.name,
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );
    }

    throw Exception('No suitable audio format found');
  }

  @override
  Future<AudioFeatures?> getAudioFeatures(String trackId) async {
    return null;
  }

  @override
  Future<List<UnifiedTrack>> search(String query,
      {int limit = 20, int offset = 0}) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/search', data: {
      'context': _getContext(),
      'query': query,
    });

    final tracks = <UnifiedTrack>[];
    final contents = response.data['contents']?['sectionListRenderer']
            ?['contents'] as List? ??
        [];

    for (final section in contents) {
      final shelf = section['musicShelfRenderer'];
      if (shelf == null) continue;

      final items = shelf['contents'] as List? ?? [];
      for (final item in items) {
        final renderer = item['musicResponsiveListItemRenderer'];
        if (renderer == null) continue;

        final flexColumns = renderer['flexColumns'] as List? ?? [];
        if (flexColumns.isEmpty) continue;

        final titleColumn = flexColumns[0];
        final titleRenderer =
            titleColumn['musicResponsiveListItemFlexColumnRenderer'];
        final titleText = titleRenderer?['text']?['runs']?[0]?['text'] ?? '';

        String artist = '';
        String videoId = '';
        String coverUrl = 'https://via.placeholder.com/300';

        if (flexColumns.length > 1) {
          final artistColumn = flexColumns[1];
          final artistRenderer =
              artistColumn['musicResponsiveListItemFlexColumnRenderer'];
          artist = artistRenderer?['text']?['runs']?[0]?['text'] ?? '';
        }

        videoId = item['videoId'] ?? '';

        final thumbnail = item['thumbnail'];
        if (thumbnail is Map) {
          final thumbnailRenderer = thumbnail['musicThumbnailRenderer'];
          final thumbnails =
              thumbnailRenderer?['thumbnail']?['thumbnails'] as List? ?? [];
          if (thumbnails.isNotEmpty) {
            coverUrl = thumbnails.last['url'] ?? coverUrl;
          }
        }

        if (titleText.isNotEmpty) {
          tracks.add(UnifiedTrack(
            id: _uuid.v4(),
            sourceId: videoId,
            platform: Platform.youtubeMusic,
            title: titleText,
            artists: [
              UnifiedArtist(
                id: artist.isNotEmpty ? artist : 'unknown',
                sourceId: artist.isNotEmpty ? artist : 'unknown',
                platform: Platform.youtubeMusic,
                name: artist.isNotEmpty ? artist : 'Unknown Artist',
                imageUrl: null,
                genres: [],
              )
            ],
            album: UnifiedAlbum(
              id: videoId,
              sourceId: videoId,
              platform: Platform.youtubeMusic,
              title: titleText,
              coverUrl: coverUrl,
              releaseDate: DateTime.now(),
              tracks: [],
            ),
            durationMs: 0,
            genres: [],
            mood: [],
            colorPalette: null,
            bitrate: 320,
            format: AudioFormat.mp4,
            streamUrl: null,
            playCount: 0,
            lastPlayed: DateTime.now(),
            isLocal: false,
          ));
        }

        if (tracks.length >= limit) break;
      }
      if (tracks.length >= limit) break;
    }

    return tracks;
  }

  @override
  Future<List<String>> searchSuggestions(String query, {int limit = 5}) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) return [];

    await _setAccessToken(tokens.accessToken);

    try {
      final response = await _dio.post('/search', data: {
        'context': _getContext(),
        'query': query,
      });

      final suggestions = <String>[];
      final contents = response.data['contents']?['sectionListRenderer']
              ?['contents'] as List? ??
          [];

      for (final section in contents) {
        final shelf = section['musicShelfRenderer'];
        if (shelf == null) continue;

        final items = shelf['contents'] as List? ?? [];
        for (final item in items) {
          final renderer = item['musicResponsiveListItemRenderer'];
          if (renderer == null) continue;

          final flexColumns = renderer['flexColumns'] as List? ?? [];
          if (flexColumns.isEmpty) continue;

          final titleColumn = flexColumns[0];
          final titleRenderer =
              titleColumn['musicResponsiveListItemFlexColumnRenderer'];
          final titleText = titleRenderer?['text']?['runs']?[0]?['text'] ?? '';

          if (titleText.isNotEmpty) {
            suggestions.add(titleText);
          }

          if (suggestions.length >= limit) break;
        }
        if (suggestions.length >= limit) break;
      }

      return suggestions;
    } catch (e) {
      AppLogger.w('YouTubeMusicAdapter', 'Failed to fetch suggestions: $e');
      return [];
    }
  }

  Map<String, dynamic> _getContext() {
    return {
      'client': {
        'clientName': 'WEB_REMIX',
        'clientVersion': '1.20240101.01.00',
        'hl': 'en',
        'gl': 'US',
      },
    };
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
