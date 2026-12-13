import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/home/home_screen.dart';
import 'package:maybe/shared/models/unified.dart';

import '../../helpers/fake_platform_adapter.dart';
import '../../helpers/test_app.dart';

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('shows the wordmark, a time-of-day greeting and service filter',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpScreen(tester, const HomeScreen());

    expect(find.text('May~be'), findsOneWidget);
    expect(
      find.textContaining(
          RegExp(r'^(MONDAY|TUESDAY|WEDNESDAY|THURSDAY|FRIDAY|SATURDAY|SUNDAY) '
              r'(MORNING|AFTERNOON|EVENING|NIGHT)$')),
      findsOneWidget,
    );
    expect(find.textContaining('maybe?', findRichText: true), findsOneWidget);
    for (final label in ['All', 'Spotify', 'YouTube', 'Apple']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('asks to connect a service when the library is empty',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpScreen(tester, const HomeScreen());

    expect(find.text('Bring your music in'), findsOneWidget);
    expect(find.text('Connect a service'), findsOneWidget);
    expect(find.text('Jump back in'), findsNothing);
  });

  testWidgets('lists playlists from the library', (tester) async {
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

    expect(find.text('Jump back in'), findsOneWidget);
    expect(find.text('Your playlists'), findsOneWidget);
    // Shown once as a quick tile and once as a playlist card.
    expect(find.text('Road Trip'), findsNWidgets(2));
    expect(find.text('12 songs'), findsOneWidget);
    expect(find.text('Bring your music in'), findsNothing);
  });
}
