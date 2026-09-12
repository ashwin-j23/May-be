import 'package:uuid/uuid.dart';
import '../../shared/models/unified.dart';

class MetadataNormalizer {
  static const _uuid = Uuid();

  static UnifiedTrack normalizeSpotifyTrack(dynamic json) {
    return UnifiedTrack(
      id: _uuid.v4(),
      sourceId: json['id'],
      platform: Platform.spotify,
      title: json['name'],
      artists: (json['artists'] as List)
          .map((a) => UnifiedArtist(
                id: a['id'],
                sourceId: a['id'],
                platform: Platform.spotify,
                name: a['name'],
                imageUrl: null,
                genres: [],
              ))
          .toList(),
      album: UnifiedAlbum(
        id: json['album']['id'],
        sourceId: json['album']['id'],
        platform: Platform.spotify,
        title: json['album']['name'],
        coverUrl: json['album']['images']?.first['url'] ?? '',
        releaseDate:
            DateTime.tryParse(json['album']['release_date']) ?? DateTime.now(),
        tracks: [],
      ),
      durationMs: json['duration_ms'],
      genres: [],
      mood: [],
      colorPalette: null,
      bitrate: 320,
      format: AudioFormat.mp3,
      streamUrl: null,
      playCount: 0,
      lastPlayed: DateTime.now(),
      isLocal: false,
    );
  }

  static UnifiedTrack normalizeYTMResponse(dynamic json) {
    final videoDetails = json['videoDetails'];
    return UnifiedTrack(
      id: _uuid.v4(),
      sourceId: videoDetails['videoId'],
      platform: Platform.youtubeMusic,
      title: videoDetails['title'],
      artists: [
        UnifiedArtist(
          id: videoDetails['channelId'],
          sourceId: videoDetails['channelId'],
          platform: Platform.youtubeMusic,
          name: videoDetails['author'],
          imageUrl: null,
          genres: [],
        )
      ],
      album: UnifiedAlbum(
        id: videoDetails['videoId'],
        sourceId: videoDetails['videoId'],
        platform: Platform.youtubeMusic,
        title: videoDetails['title'],
        coverUrl: videoDetails['thumbnail']['thumbnails']?.last['url'] ?? '',
        releaseDate:
            DateTime.tryParse(videoDetails['uploadDate']) ?? DateTime.now(),
        tracks: [],
      ),
      durationMs:
          (int.tryParse(videoDetails['lengthSeconds'] ?? '0') ?? 0) * 1000,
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
}
