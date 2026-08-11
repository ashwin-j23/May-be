import 'package:dio/dio.dart';
import '../../shared/models/unified.dart';
import '../../shared/utils/metadata_normalizer.dart';
import '../auth/token_vault.dart';
import 'platform_adapter.dart';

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
        ));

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
  Future<UnifiedTrack> getTrackMetadata(String trackId) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');
    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/search', data: {
      'context': _getContext(),
      'query': trackId,
    });

    final contents = response.data['contents']?['tabbedSearchResultsRenderer']?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']?['contents'] as List? ?? [];
    for (final section in contents) {
      final items = section['musicShelfRenderer']?['contents'] as List? ?? [];
      for (final item in items) {
        final trackData = item['musicResponsiveListItemRenderer'];
        if (trackData == null) continue;
        final videoId = _extractVideoId(trackData);
        if (videoId == trackId) {
          return _normalizeTrackFromSearchItem(trackData)!;
        }
      }
    }
    throw Exception('Track not found');
  }

  @override
  Future<List<UnifiedTrack>> searchTracks(String query, {int limit = 20, int offset = 0}) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');
    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/search', data: {
      'context': _getContext(),
      'query': query,
    });

    final contents = response.data['contents']?['tabbedSearchResultsRenderer']?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']?['contents'] as List? ?? [];
    final tracks = <UnifiedTrack>[];
    for (final section in contents) {
      final items = section['musicShelfRenderer']?['contents'] as List? ?? [];
      for (final item in items.take(limit)) {
        final trackData = item['musicResponsiveListItemRenderer'];
        if (trackData == null) continue;
        final track = _normalizeTrackFromSearchItem(trackData);
        if (track != null) tracks.add(track);
      }
    }
    return tracks;
  }

  @override
  Future<List<UnifiedAlbum>> searchAlbums(String query, {int limit = 20, int offset = 0}) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');
    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/search', data: {
      'context': _getContext(),
      'query': query,
      'params': 'EgWKAQIYAWoKEAMQBBAJEAo=',
    });

    final contents = response.data['contents']?['tabbedSearchResultsRenderer']?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']?['contents'] as List? ?? [];
    final albums = <UnifiedAlbum>[];
    for (final section in contents) {
      final items = section['musicShelfRenderer']?['contents'] as List? ?? [];
      for (final item in items.take(limit)) {
        final albumData = item['musicResponsiveListItemRenderer'];
        if (albumData == null) continue;
        final album = _normalizeAlbumFromSearchItem(albumData);
        if (album != null) albums.add(album);
      }
    }
    return albums;
  }

  @override
  Future<List<UnifiedArtist>> searchArtists(String query, {int limit = 20, int offset = 0}) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');
    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/search', data: {
      'context': _getContext(),
      'query': query,
      'params': 'EgWKAQIYAWoKEAMQBBAJEAo=',
    });

    final contents = response.data['contents']?['tabbedSearchResultsRenderer']?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']?['contents'] as List? ?? [];
    final artists = <UnifiedArtist>[];
    for (final section in contents) {
      final items = section['musicShelfRenderer']?['contents'] as List? ?? [];
      for (final item in items.take(limit)) {
        final artistData = item['musicResponsiveListItemRenderer'];
        if (artistData == null) continue;
        final artist = _normalizeArtistFromSearchItem(artistData);
        if (artist != null) artists.add(artist);
      }
    }
    return artists;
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
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');
    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/browse', data: {
      'context': _getContext(),
      'browseId': 'FEmusic_liked_playlist',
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
  Future<List<UnifiedAlbum>> fetchSavedAlbums({int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');
    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/browse', data: {
      'context': _getContext(),
      'browseId': 'FEmusic_library_albums',
    });

    final contents = response.data['contents']?['singleColumnBrowseResultsRenderer']?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']?['contents'];
    if (contents == null) return [];

    final albums = <UnifiedAlbum>[];
    for (final section in contents) {
      final items = section['musicShelfRenderer']?['contents'] ?? [];
      for (final item in items) {
        final albumData = item['musicTwoRowItemRenderer'];
        if (albumData == null) continue;
        final album = _normalizeAlbumFromSearchItem(albumData);
        if (album != null) albums.add(album);
      }
    }

    return albums;
  }

  @override
  Future<List<UnifiedArtist>> fetchFollowedArtists({int limit = 50, int offset = 0}) async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) throw Exception('Not authenticated');
    await _setAccessToken(tokens.accessToken);

    final response = await _dio.post('/browse', data: {
      'context': _getContext(),
      'browseId': 'FEmusic_library_artists',
    });

    final contents = response.data['contents']?['singleColumnBrowseResultsRenderer']?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']?['contents'];
    if (contents == null) return [];

    final artists = <UnifiedArtist>[];
    for (final section in contents) {
      final items = section['musicShelfRenderer']?['contents'] ?? [];
      for (final item in items) {
        final artistData = item['musicTwoRowItemRenderer'];
        if (artistData == null) continue;
        final artist = _normalizeArtistFromSearchItem(artistData);
        if (artist != null) artists.add(artist);
      }
    }

    return artists;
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
        format: (best['mimeType']?.toString().contains('mp4') == true ? AudioFormat.mp4 : AudioFormat.aac).name,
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

  String? _extractVideoId(Map<String, dynamic> item) {
    final flexColumns = item['flexColumns'] as List?;
    if (flexColumns == null || flexColumns.isEmpty) return null;
    final runs = flexColumns.first['musicResponsiveListItemFixedColumnRenderer']?['text']?['runs'] as List?;
    if (runs == null || runs.isEmpty) return null;
    final navEndpoint = runs.first['navigationEndpoint'] as Map?;
    return navEndpoint?['watchEndpoint']?['videoId'] as String?;
  }

  UnifiedTrack? _normalizeTrackFromSearchItem(Map<String, dynamic> item) {
    final flexColumns = item['flexColumns'] as List?;
    if (flexColumns == null || flexColumns.isEmpty) return null;

    final videoId = _extractVideoId(item);
    final titleRuns = item['title']?['runs'] as List? ?? [];
    final title = titleRuns.map((r) => r['text']).join('');

    final subtitleRuns = item['subtitle']?['runs'] as List? ?? [];
    final author = subtitleRuns.isNotEmpty ? subtitleRuns.first['text'] : '';

    final thumbnails = item['thumbnails']?['thumbnails'] as List? ?? [];
    final thumbnailUrl = thumbnails.isNotEmpty ? thumbnails.last['url'] : '';

    final durationText = item['length']?['simpleText'] as String? ?? '0';
    final durationMs = int.tryParse(durationText) ?? 0;

    if (videoId == null || videoId.isEmpty) return null;

    return UnifiedTrack(
      id: videoId,
      sourceId: videoId,
      platform: Platform.youtubeMusic,
      title: title,
      artists: [UnifiedArtist(
        id: author,
        sourceId: author,
        platform: Platform.youtubeMusic,
        name: author,
        imageUrl: null,
        genres: [],
      )],
      album: UnifiedAlbum(
        id: videoId,
        sourceId: videoId,
        platform: Platform.youtubeMusic,
        title: title,
        coverUrl: thumbnailUrl,
        releaseDate: DateTime.now(),
        tracks: [],
      ),
      durationMs: durationMs,
      genres: [],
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

  UnifiedAlbum? _normalizeAlbumFromSearchItem(Map<String, dynamic> item) {
    final videoId = _extractVideoId(item);
    final titleRuns = item['title']?['runs'] as List? ?? [];
    final title = titleRuns.map((r) => r['text']).join('');
    final thumbnails = item['thumbnails']?['thumbnails'] as List? ?? [];
    final thumbnailUrl = thumbnails.isNotEmpty ? thumbnails.last['url'] : '';

    if (videoId == null || videoId.isEmpty) return null;

    return UnifiedAlbum(
      id: videoId,
      sourceId: videoId,
      platform: Platform.youtubeMusic,
      title: title,
      coverUrl: thumbnailUrl,
      releaseDate: DateTime.now(),
      tracks: [],
    );
  }

  UnifiedArtist? _normalizeArtistFromSearchItem(Map<String, dynamic> item) {
    final videoId = _extractVideoId(item);
    final titleRuns = item['title']?['runs'] as List? ?? [];
    final name = titleRuns.map((r) => r['text']).join('');
    final thumbnails = item['thumbnails']?['thumbnails'] as List? ?? [];
    final thumbnailUrl = thumbnails.isNotEmpty ? thumbnails.last['url'] : '';

    if (videoId == null || videoId.isEmpty) return null;

    return UnifiedArtist(
      id: videoId,
      sourceId: videoId,
      platform: Platform.youtubeMusic,
      name: name,
      imageUrl: thumbnailUrl,
      genres: [],
    );
  }
}
