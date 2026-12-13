import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/shared/models/unified.dart';

void main() {
  group('UnifiedTrack', () {
    final track = UnifiedTrack(
      id: 'track-1',
      sourceId: 'src-1',
      platform: Platform.spotify,
      title: 'Test Track',
      artists: [
        UnifiedArtist(
          id: 'artist-1',
          sourceId: 'src-artist-1',
          platform: Platform.spotify,
          name: 'Test Artist',
        )
      ],
      album: UnifiedAlbum(
        id: 'album-1',
        sourceId: 'src-album-1',
        platform: Platform.spotify,
        title: 'Test Album',
        coverUrl: 'https://example.com/cover.jpg',
        releaseDate: DateTime(2024, 1, 1),
      ),
      durationMs: 180000,
      lastPlayed: DateTime(2024, 6, 1),
    );

    test('constructor sets all fields', () {
      expect(track.id, 'track-1');
      expect(track.sourceId, 'src-1');
      expect(track.platform, Platform.spotify);
      expect(track.title, 'Test Track');
      expect(track.artists.length, 1);
      expect(track.artists.first.name, 'Test Artist');
      expect(track.album.title, 'Test Album');
      expect(track.durationMs, 180000);
      expect(track.genres, isEmpty);
      expect(track.mood, isEmpty);
      expect(track.bitrate, 320);
      expect(track.format, AudioFormat.mp3);
      expect(track.playCount, 0);
      expect(track.isLocal, false);
    });

    test('copyWith updates only specified fields', () {
      final copy = track.copyWith(title: 'New Title', playCount: 5);
      expect(copy.title, 'New Title');
      expect(copy.playCount, 5);
      expect(copy.id, track.id);
      expect(copy.platform, track.platform);
    });

    test('artistNames joins artist names', () {
      expect(track.artistNames, 'Test Artist');
    });

    test('artistNames joins multiple artists', () {
      final multiArtistTrack = track.copyWith(
        artists: [
          UnifiedArtist(
            id: 'a1',
            sourceId: 's1',
            platform: Platform.spotify,
            name: 'A',
          ),
          UnifiedArtist(
            id: 'a2',
            sourceId: 's2',
            platform: Platform.spotify,
            name: 'B',
          ),
        ],
      );
      expect(multiArtistTrack.artistNames, 'A, B');
    });
  });

  group('UnifiedArtist', () {
    test('constructor sets fields', () {
      final artist = UnifiedArtist(
        id: 'artist-1',
        sourceId: 'src-1',
        platform: Platform.spotify,
        name: 'Test Artist',
        imageUrl: 'https://example.com/img.jpg',
        genres: ['pop', 'rock'],
      );
      expect(artist.id, 'artist-1');
      expect(artist.name, 'Test Artist');
      expect(artist.imageUrl, 'https://example.com/img.jpg');
      expect(artist.genres, ['pop', 'rock']);
    });
  });

  group('UnifiedAlbum', () {
    test('constructor sets fields', () {
      final album = UnifiedAlbum(
        id: 'album-1',
        sourceId: 'src-1',
        platform: Platform.spotify,
        title: 'Test Album',
        coverUrl: 'https://example.com/cover.jpg',
        releaseDate: DateTime(2024, 1, 1),
        tracks: [
          UnifiedTrack(
            id: 't1',
            sourceId: 's1',
            platform: Platform.spotify,
            title: 'T1',
            artists: [],
            album: UnifiedAlbum(
              id: 'a1',
              sourceId: 's1',
              platform: Platform.spotify,
              title: 'A',
              coverUrl: '',
              releaseDate: DateTime.now(),
            ),
            durationMs: 1000,
            lastPlayed: DateTime.now(),
          )
        ],
      );
      expect(album.id, 'album-1');
      expect(album.title, 'Test Album');
      expect(album.tracks.length, 1);
      expect(album.tracks.first.title, 'T1');
    });
  });

  group('UnifiedPlaylist', () {
    test('constructor sets fields', () {
      final playlist = UnifiedPlaylist(
        id: 'pl-1',
        sourceId: 'src-1',
        platform: Platform.spotify,
        name: 'My Playlist',
        description: 'A test playlist',
        coverUrl: 'https://example.com/cover.jpg',
        trackCount: 10,
        isOwner: true,
        collaborative: false,
        lastModified: DateTime(2024, 6, 1),
      );
      expect(playlist.id, 'pl-1');
      expect(playlist.name, 'My Playlist');
      expect(playlist.trackCount, 10);
      expect(playlist.isOwner, true);
      expect(playlist.collaborative, false);
    });
  });

  group('ColorPalette', () {
    test('constructor sets all colors', () {
      const palette = ColorPalette(
        primary: Color(0xFFFF0000),
        secondary: Color(0xFF00FF00),
        accent: Color(0xFF0000FF),
        background: Color(0xFFFFFFFF),
        surface: Color(0xFFCCCCCC),
      );
      expect(palette.primary, const Color(0xFFFF0000));
      expect(palette.background, const Color(0xFFFFFFFF));
    });
  });

  group('AudioFeatures', () {
    test('constructor sets features', () {
      const features = AudioFeatures(
        danceability: 0.8,
        energy: 0.9,
        valence: 0.7,
        acousticness: 0.1,
        tempo: 120.0,
      );
      expect(features.danceability, 0.8);
      expect(features.tempo, 120.0);
    });
  });

  group('StreamConfig', () {
    test('constructor sets fields', () {
      final config = StreamConfig(
        url: 'https://example.com/stream.mp3',
        bitrate: 320,
        format: 'mp3',
        expiresAt: DateTime(2024, 6, 1),
      );
      expect(config.url, 'https://example.com/stream.mp3');
      expect(config.bitrate, 320);
      expect(config.format, 'mp3');
    });
  });

  group('StreamOption', () {
    test('constructor sets fields', () {
      const option = StreamOption(
        url: 'https://example.com/stream.mp3',
        bitrate: 320,
        format: 'mp3',
        mimeType: 'audio/mpeg',
      );
      expect(option.url, 'https://example.com/stream.mp3');
      expect(option.mimeType, 'audio/mpeg');
    });
  });

  group('LibrarySummary', () {
    test('constructor sets counts', () {
      const summary = LibrarySummary(
        platform: Platform.spotify,
        totalPlaylists: 5,
        totalTracks: 100,
        totalArtists: 20,
        totalAlbums: 10,
      );
      expect(summary.totalPlaylists, 5);
      expect(summary.totalTracks, 100);
    });
  });

  group('MoodThemeConfig', () {
    test('presets contains all MoodTag values', () {
      expect(MoodThemeConfig.presets.length, MoodTag.values.length);
      for (final tag in MoodTag.values) {
        expect(MoodThemeConfig.presets.containsKey(tag), isTrue);
      }
    });

    test('preset values are valid', () {
      final happy = MoodThemeConfig.presets[MoodTag.happy]!;
      expect(happy.animationSpeed, 1.2);
      expect(happy.blurStyle, BlurStyle.normal);
    });
  });

  group('AudioQualityConfig', () {
    test('constructor sets fields', () {
      const config = AudioQualityConfig(
        name: 'LOSSLESS',
        bitrate: 1411,
        formats: ['flac', 'alac'],
      );
      expect(config.name, 'LOSSLESS');
      expect(config.bitrate, 1411);
      expect(config.formats, ['flac', 'alac']);
    });
  });

  group('Enums', () {
    test('Platform has expected values', () {
      expect(Platform.values.length, 4);
      expect(Platform.values, contains(Platform.spotify));
      expect(Platform.values, contains(Platform.youtubeMusic));
      expect(Platform.values, contains(Platform.appleMusic));
      expect(Platform.values, contains(Platform.unknown));
    });

    test('AudioFormat has expected values', () {
      expect(AudioFormat.values.length, 6);
    });

    test('AudioQuality has expected values', () {
      expect(AudioQuality.values.length, 4);
    });

    test('UserSubscriptionTier has expected values', () {
      expect(UserSubscriptionTier.values.length, 2);
    });

    test('MoodTag has expected values', () {
      expect(MoodTag.values.length, 7);
    });
  });
}
