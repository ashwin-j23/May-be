import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/shared/models/unified.dart';
import 'package:maybe/shared/utils/metadata_normalizer.dart';

void main() {
  group('MetadataNormalizer', () {
    test('normalizeSpotifyTrack maps Spotify JSON correctly', () {
      final json = {
        'id': 'spotify-track-1',
        'name': 'Spotify Track',
        'artists': [
          {'id': 'artist-1', 'name': 'Artist A'},
          {'id': 'artist-2', 'name': 'Artist B'},
        ],
        'album': {
          'id': 'album-1',
          'name': 'Spotify Album',
          'images': [
            {'url': 'https://example.com/cover.jpg'}
          ],
          'release_date': '2024-01-01',
        },
        'duration_ms': 210000,
      };

      final track = MetadataNormalizer.normalizeSpotifyTrack(json);

      expect(track.sourceId, 'spotify-track-1');
      expect(track.platform, Platform.spotify);
      expect(track.title, 'Spotify Track');
      expect(track.artists.length, 2);
      expect(track.artists.first.name, 'Artist A');
      expect(track.album.title, 'Spotify Album');
      expect(track.album.coverUrl, 'https://example.com/cover.jpg');
      expect(track.durationMs, 210000);
      expect(track.format, AudioFormat.mp3);
      expect(track.bitrate, 320);
      expect(track.isLocal, false);
      expect(track.playCount, 0);
    });

    test('normalizeSpotifyTrack handles missing images', () {
      final json = {
        'id': 'track-1',
        'name': 'Track',
        'artists': [
          {'id': 'a1', 'name': 'A'}
        ],
        'album': {
          'id': 'album-1',
          'name': 'Album',
          'release_date': '2024-01-01',
        },
        'duration_ms': 180000,
      };

      final track = MetadataNormalizer.normalizeSpotifyTrack(json);
      expect(track.album.coverUrl, '');
    });

    test('normalizeSpotifyTrack handles invalid release date', () {
      final json = {
        'id': 'track-1',
        'name': 'Track',
        'artists': [
          {'id': 'a1', 'name': 'A'}
        ],
        'album': {
          'id': 'album-1',
          'name': 'Album',
          'release_date': 'not-a-date',
          'images': [],
        },
        'duration_ms': 180000,
      };

      final track = MetadataNormalizer.normalizeSpotifyTrack(json);
      expect(track.album.releaseDate, isA<DateTime>());
    });

    test('normalizeYTMResponse maps YouTube Music JSON correctly', () {
      final json = {
        'videoDetails': {
          'videoId': 'yt-video-1',
          'title': 'YouTube Track',
          'author': 'YT Author',
          'channelId': 'channel-1',
          'thumbnail': {
            'thumbnails': [
              {'url': 'https://example.com/thumb1.jpg'},
              {'url': 'https://example.com/thumb2.jpg'},
            ],
          },
          'uploadDate': '2024-02-01',
          'lengthSeconds': '240',
        },
      };

      final track = MetadataNormalizer.normalizeYTMResponse(json);

      expect(track.sourceId, 'yt-video-1');
      expect(track.platform, Platform.youtubeMusic);
      expect(track.title, 'YouTube Track');
      expect(track.artists.length, 1);
      expect(track.artists.first.name, 'YT Author');
      expect(track.artists.first.sourceId, 'channel-1');
      expect(track.album.title, 'YouTube Track');
      expect(track.album.coverUrl, 'https://example.com/thumb2.jpg');
      expect(track.durationMs, 240000);
      expect(track.format, AudioFormat.mp4);
      expect(track.bitrate, 320);
    });

    test('normalizeYTMResponse handles missing thumbnail', () {
      final json = {
        'videoDetails': {
          'videoId': 'yt-1',
          'title': 'YT Track',
          'author': 'Author',
          'channelId': 'ch-1',
          'uploadDate': '2024-02-01',
          'lengthSeconds': '120',
        },
      };

      final track = MetadataNormalizer.normalizeYTMResponse(json);
      expect(track.album.coverUrl, '');
    });

    test('normalizeYTMResponse handles missing lengthSeconds', () {
      final json = {
        'videoDetails': {
          'videoId': 'yt-1',
          'title': 'YT Track',
          'author': 'Author',
          'channelId': 'ch-1',
          'uploadDate': '2024-02-01',
          'lengthSeconds': null,
        },
      };

      final track = MetadataNormalizer.normalizeYTMResponse(json);
      expect(track.durationMs, 0);
    });

    test('normalizeYTMResponse handles invalid upload date', () {
      final json = {
        'videoDetails': {
          'videoId': 'yt-1',
          'title': 'YT Track',
          'author': 'Author',
          'channelId': 'ch-1',
          'uploadDate': 'invalid',
          'lengthSeconds': '120',
        },
      };

      final track = MetadataNormalizer.normalizeYTMResponse(json);
      expect(track.album.releaseDate, isA<DateTime>());
    });
  });
}
