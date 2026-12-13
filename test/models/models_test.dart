import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/shared/models/track.dart';
import 'package:maybe/shared/models/platform.dart';
import 'package:maybe/shared/models/artist.dart';
import 'package:maybe/shared/models/album.dart';
import 'package:maybe/shared/models/playlist.dart';
import 'package:maybe/shared/models/color_palette.dart';
import 'package:flutter/material.dart';

void main() {
  group('UnifiedTrack', () {
    test('creates instance with required fields', () {
      final track = UnifiedTrack(
        id: '1',
        sourceId: 'spotify:track:123',
        platform: Platform.spotify,
        title: 'Test Track',
        artists: [
          UnifiedArtist(
            id: 'artist-1',
            sourceId: 'artist-1',
            platform: Platform.spotify,
            name: 'Test Artist',
          )
        ],
        album: UnifiedAlbum(
          id: 'album-1',
          sourceId: 'album-1',
          platform: Platform.spotify,
          title: 'Test Album',
          coverUrl: 'https://example.com/cover.jpg',
          releaseDate: DateTime(2024, 1, 1),
        ),
        durationMs: 180000,
        lastPlayed: DateTime(2024, 1, 1),
      );

      expect(track.id, '1');
      expect(track.sourceId, 'spotify:track:123');
      expect(track.platform, Platform.spotify);
      expect(track.title, 'Test Track');
      expect(track.durationMs, 180000);
      expect(track.artists, hasLength(1));
      expect(track.artists.first.name, 'Test Artist');
      expect(track.album.title, 'Test Album');
    });

    test('copyWith updates specified fields', () {
      final track = UnifiedTrack(
        id: '1',
        sourceId: 'spotify:track:123',
        platform: Platform.spotify,
        title: 'Original',
        artists: [
          UnifiedArtist(
            id: 'a',
            sourceId: 'a',
            platform: Platform.spotify,
            name: 'Artist',
          )
        ],
        album: UnifiedAlbum(
          id: 'album-1',
          sourceId: 'album-1',
          platform: Platform.spotify,
          title: 'Album',
          coverUrl: 'https://example.com/cover.jpg',
          releaseDate: DateTime(2024, 1, 1),
        ),
        durationMs: 180000,
        lastPlayed: DateTime(2024, 1, 1),
      );

      final updated = track.copyWith(title: 'Updated', playCount: 10);

      expect(updated.title, 'Updated');
      expect(updated.playCount, 10);
      expect(updated.id, track.id);
      expect(updated.artists, track.artists);
    });

    test('artistNames joins multiple artists', () {
      final track = UnifiedTrack(
        id: '1',
        sourceId: '1',
        platform: Platform.spotify,
        title: 'Test',
        artists: [
          UnifiedArtist(
              id: 'a', sourceId: 'a', platform: Platform.spotify, name: 'A'),
          UnifiedArtist(
              id: 'b', sourceId: 'b', platform: Platform.spotify, name: 'B'),
        ],
        album: UnifiedAlbum(
          id: '1',
          sourceId: '1',
          platform: Platform.spotify,
          title: 'Album',
          coverUrl: 'https://example.com/cover.jpg',
          releaseDate: DateTime(2024, 1, 1),
        ),
        durationMs: 180000,
        lastPlayed: DateTime(2024, 1, 1),
      );

      expect(track.artistNames, 'A, B');
    });

    test('default values are applied', () {
      final track = UnifiedTrack(
        id: '1',
        sourceId: '1',
        platform: Platform.spotify,
        title: 'Test',
        artists: [
          UnifiedArtist(
              id: 'a', sourceId: 'a', platform: Platform.spotify, name: 'A')
        ],
        album: UnifiedAlbum(
          id: '1',
          sourceId: '1',
          platform: Platform.spotify,
          title: 'Album',
          coverUrl: 'https://example.com/cover.jpg',
          releaseDate: DateTime(2024, 1, 1),
        ),
        durationMs: 180000,
        lastPlayed: DateTime(2024, 1, 1),
      );

      expect(track.genres, isEmpty);
      expect(track.mood, isEmpty);
      expect(track.bitrate, 320);
      expect(track.format, AudioFormat.mp3);
      expect(track.playCount, 0);
      expect(track.isLocal, false);
    });
  });

  group('UnifiedPlaylist', () {
    test('creates instance', () {
      final playlist = UnifiedPlaylist(
        id: 'playlist-1',
        sourceId: 'spotify:playlist:123',
        platform: Platform.spotify,
        name: 'My Playlist',
        description: 'A test playlist',
        coverUrl: 'https://example.com/cover.jpg',
        trackCount: 10,
        isOwner: true,
        collaborative: false,
        lastModified: DateTime(2024, 1, 1),
      );

      expect(playlist.name, 'My Playlist');
      expect(playlist.trackCount, 10);
      expect(playlist.isOwner, true);
    });

    test('copyWith updates specified fields', () {
      final playlist = UnifiedPlaylist(
        id: '1',
        sourceId: '1',
        platform: Platform.spotify,
        name: 'Original',
        coverUrl: 'https://example.com/cover.jpg',
        trackCount: 5,
        isOwner: false,
        collaborative: false,
        lastModified: DateTime(2024, 1, 1),
      );

      final updated = playlist.copyWith(name: 'Updated', trackCount: 15);

      expect(updated.name, 'Updated');
      expect(updated.trackCount, 15);
      expect(updated.id, playlist.id);
    });
  });

  group('ColorPalette', () {
    test('creates instance with colors', () {
      final palette = ColorPalette(
        primary: const Color(0xFFFFD93D),
        secondary: const Color(0xFFFF6B6B),
        accent: const Color(0xFF535353),
        background: const Color(0xFF121212),
        surface: const Color(0xFF1E1E1E),
      );

      expect(palette.primary, const Color(0xFFFFD93D));
      expect(palette.background, const Color(0xFF121212));
    });
  });

  group('Platform enum', () {
    test('all platforms are defined', () {
      expect(Platform.values, hasLength(4));
      expect(Platform.values, contains(Platform.spotify));
      expect(Platform.values, contains(Platform.youtubeMusic));
      expect(Platform.values, contains(Platform.appleMusic));
      expect(Platform.values, contains(Platform.unknown));
    });
  });

  group('AudioFormat enum', () {
    test('all formats are defined', () {
      expect(AudioFormat.values, hasLength(6));
      expect(AudioFormat.values, contains(AudioFormat.mp3));
      expect(AudioFormat.values, contains(AudioFormat.flac));
    });
  });
}
