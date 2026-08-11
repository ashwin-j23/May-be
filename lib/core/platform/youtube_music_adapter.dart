import 'package:dio/dio.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'platform_adapter.dart';
import '../../shared/models/unified.dart';
import '../../shared/utils/metadata_normalizer.dart';
import '../auth/token_vault.dart';

class YouTubeMusicAdapter implements PlatformAdapter {
  final TokenVault _vault;
  final Dio _dio;

  YouTubeMusicAdapter(this._vault)
      : _dio = Dio(BaseOptions(
          baseUrl: 'https://music.youtube.com/youtubei/v1',
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': 'Mozilla/5.0 (Linux; Android 10; SM-G973F) AppleWebKit/537.36',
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
  Future<List<UnifiedPlaylist>> fetchPlaylists({int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/browse', data: {
      'context': _getContext(),
      'browseId': 'FEmusic_playlists_library',
    });

    final contents = response.data['contents']?['singleColumnBrowseResultsRenderer']?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']?['contents'];
    if (contents == null) return [];

    final playlists = <UnifiedPlaylist>[];
    for (final section in contents) {
      final items = section['musicPlaylistShelfRenderer']?['contents'] ?? 
                    section['musicShelfRenderer']?['contents'] ?? [];
      for (final item in items) {
        final playlistData = item['musicPlaylistRenderer'] ?? item['musicTwoRowItemRenderer'];
        if (playlistData == null) continue;
        
        playlists.add(UnifiedPlaylist(
          id: playlistData['playlistId'] ?? '',
          sourceId: playlistData['playlistId'] ?? '',
          platform: Platform.youtubeMusic,
          name: playlistData['title']?['simpleText'] ?? playlistData['title']?['runs']?[0]?['text'] ?? '',
          description: playlistData['description']?['simpleText'],
          coverUrl: playlistData['thumbnails']?[0]?['url'] ?? 'https://via.placeholder.com/300',
          trackCount: int.tryParse(playlistData['itemCount']?.replaceAll(',', '') ?? '0') ?? 0,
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

    final contents = response.data['contents']?['singleColumnBrowseResultsRenderer']?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']?['contents'];
    if (contents == null) return [];

    final tracks = <UnifiedTrack>[];
    for (final section in contents) {
      final items = section['musicPlaylistShelfRenderer']?['contents'] ?? 
                    section['musicShelfRenderer']?['contents'] ?? [];
      for (final item in items) {
        final trackData = item['musicPlaylistRenderer'] ?? item['musicTwoRowItemRenderer'];
        if (trackData == null) continue;
        
        tracks.add(MetadataNormalizer.normalizeYTMResponse({
          'videoDetails': {
            'videoId': trackData['videoId'] ?? '',
            'title': trackData['title']?['simpleText'] ?? trackData['title']?['runs']?[0]?['text'] ?? '',
            'author': trackData['artist']?['simpleText'] ?? trackData['artist']?['runs']?[0]?['text'] ?? '',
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
  Future<List<UnifiedTrack>> fetchSavedTracks({int limit = 50, int offset = 0}) async {
    return [];
  }

  @override
  Future<List<UnifiedAlbum>> fetchSavedAlbums({int limit = 50, int offset = 0}) async {
    return [];
  }

  @override
  Future<List<UnifiedArtist>> fetchFollowedArtists({int limit = 50, int offset = 0}) async {
    return [];
  }

  @override
  Future<List<UnifiedTrack>> fetchRecentlyPlayed({int limit = 20}) async {
    return [];
  }

  @override
  Future<List<UnifiedTrack>> fetchRecommendations({int limit = 20, List<String>? seedTrackIds}) async {
    return [];
  }

  @override
  Future<StreamConfig> getStreamUrl(UnifiedTrack track, AudioQuality preferredQuality) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');

    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/player', data: {
      'videoId': track.sourceId,
      'context': _getContext(),
    });

    final formats = response.data['streamingData']?['formats'] as List? ?? 
                    response.data['streamingData']?['adaptiveFormats'] as List? ?? [];

    final audioFormats = formats
        .where((f) => f['mimeType']?.toString().startsWith('audio/') == true)
        .where((f) => f['audioQuality'] == 'HIGH' || f['audioQuality'] == 'MEDIUM')
        .toList();

    audioFormats.sort((a, b) => (b['bitrate'] as int? ?? 0) - (a['bitrate'] as int? ?? 0));

    if (audioFormats.isNotEmpty) {
      final best = audioFormats.first;
      return StreamConfig(
        url: best['url'] as String,
        bitrate: best['bitrate'] as int? ?? 256,
        format: best['mimeType']?.toString().contains('mp4') == true ? AudioFormat.mp4.name : AudioFormat.aac.name,
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );
    }

    throw Exception('No suitable audio format found');
  }

  @override
  Future<AudioFeatures?> getAudioFeatures(String trackId) async {
    return null;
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
}