import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/home/home_screen.dart';
import 'package:maybe/shared/models/unified.dart';

import '../../helpers/fake_platform_adapter.dart';
import '../../helpers/test_app.dart';

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('greets the user and shows empty library stats', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpScreen(tester, const HomeScreen());

    expect(find.text('SoundBridge'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^Good (morning|afternoon|evening),$')),
        findsOneWidget);
    expect(find.text('Your unified music library awaits'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(3));
    expect(find.text('Playlists'), findsOneWidget);
    expect(find.text('Tracks'), findsOneWidget);
    expect(find.text('Albums'), findsOneWidget);
  });

  testWidgets('shows empty recently played and playlist sections',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpScreen(tester, const HomeScreen());

    expect(find.text('Recently Played'), findsOneWidget);
    expect(find.text('No recently played tracks yet. Play something!'),
        findsOneWidget);
    expect(find.text('Your Playlists'), findsOneWidget);
    expect(find.text('No playlists found. Connect a service!'), findsOneWidget);
  });

  testWidgets('lists playlists and counts from the library', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final playlist = UnifiedPlaylist(
      id: 'p1',
      sourceId: 'p1',
      platform: Platform.spotify,
      name: 'Road Trip',
      coverUrl: '',
      trackCount: 12,
      isOwner: true,
      collaborative: false,
      lastModified: DateTime(2024, 1, 1),
    );
    await pumpScreen(
      tester,
      const HomeScreen(),
      overrides: emptyLibraryOverrides(
        playlists: [playlist],
        tracks: [fakeTrack()],
      ),
    );

    expect(find.text('Road Trip'), findsOneWidget);
    expect(find.text('12 tracks'), findsOneWidget);
    expect(find.text('1'), findsNWidgets(2));
  });
}
