import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/shared/widgets/song_tile.dart';
import 'package:maybe/shared/models/track.dart';
import 'package:maybe/shared/models/platform.dart';
import 'package:maybe/shared/models/album.dart';
import 'package:maybe/shared/models/artist.dart';

void main() {
  testWidgets('SongTile displays track information', (tester) async {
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

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SongTile(track: track),
        ),
      ),
    );

    expect(find.text('Test Track'), findsOneWidget);
    expect(find.text('Test Artist'), findsOneWidget);
    expect(find.text('3:00'), findsOneWidget);
  });

  testWidgets('SongTile calls onTap when tapped', (tester) async {
    bool tapped = false;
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

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SongTile(
            track: track,
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    await tester.tap(find.byType(SongTile));
    expect(tapped, isTrue);
  });

  testWidgets('SongTile hides duration when showDuration is false',
      (tester) async {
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

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SongTile(
            track: track,
            showDuration: false,
          ),
        ),
      ),
    );

    expect(find.text('3:00'), findsNothing);
    expect(find.text('Test'), findsOneWidget);
  });

  testWidgets('SongTile shows more button when onMoreTap is provided',
      (tester) async {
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

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SongTile(
            track: track,
            onMoreTap: () {},
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.more_vert), findsOneWidget);
  });
}
