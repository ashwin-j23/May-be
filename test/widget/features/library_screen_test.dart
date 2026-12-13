import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/library/library_screen.dart';

import '../../helpers/test_app.dart';

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('shows the four library tabs', (tester) async {
    await pumpScreen(tester, const LibraryScreen());

    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Playlists'), findsOneWidget);
    expect(find.text('Tracks'), findsOneWidget);
    expect(find.text('Albums'), findsOneWidget);
    expect(find.text('Artists'), findsOneWidget);
    expect(find.byIcon(Icons.filter_list), findsOneWidget);
  });

  testWidgets('shows empty states as each tab is opened', (tester) async {
    await pumpScreen(tester, const LibraryScreen());
    expect(find.text('No playlists found'), findsOneWidget);

    for (final (tab, message) in [
      ('Tracks', 'No saved tracks'),
      ('Albums', 'No saved albums'),
      ('Artists', 'No followed artists'),
    ]) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
    }
  });
}
