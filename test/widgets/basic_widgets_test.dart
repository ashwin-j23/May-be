import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/shared/widgets/album_art.dart';
import 'package:soundbridge/shared/widgets/platform_icon.dart';
import 'package:soundbridge/shared/models/platform.dart';

void main() {
  testWidgets('AlbumArt shows placeholder when url is null', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AlbumArt(url: null, size: 100),
        ),
      ),
    );

    expect(find.byIcon(Icons.music_note), findsOneWidget);
  });

  testWidgets('AlbumArt shows placeholder when url is empty', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AlbumArt(url: '', size: 100),
        ),
      ),
    );

    expect(find.byIcon(Icons.music_note), findsOneWidget);
  });

  testWidgets('PlatformIcon shows correct icon for Spotify', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PlatformIcon(platform: Platform.spotify),
        ),
      ),
    );

    expect(find.byIcon(Icons.play_circle_filled), findsOneWidget);
  });

  testWidgets('PlatformIcon shows correct icon for YouTube Music', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PlatformIcon(platform: Platform.youtubeMusic),
        ),
      ),
    );

    expect(find.byIcon(Icons.play_circle_filled), findsOneWidget);
  });

  testWidgets('PlatformIcon shows correct icon for Apple Music', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PlatformIcon(platform: Platform.appleMusic),
        ),
      ),
    );

    expect(find.byIcon(Icons.play_circle_filled), findsOneWidget);
  });

  testWidgets('PlatformIcon shows correct icon for unknown', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          child: PlatformIcon(platform: Platform.unknown),
        ),
      ),
    );

    expect(find.byIcon(Icons.help_outline), findsOneWidget);
  });
}
