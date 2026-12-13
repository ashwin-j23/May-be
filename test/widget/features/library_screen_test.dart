import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/library/library_screen.dart';

import '../../helpers/test_app.dart';

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('shows the header and four library tabs', (tester) async {
    await pumpScreen(tester, const LibraryScreen());

    expect(find.text('Library'), findsOneWidget);
    expect(find.byTooltip('New playlist'), findsOneWidget);
    for (final tab in ['Playlists', 'Songs', 'Albums', 'Artists']) {
      expect(find.descendant(of: find.byType(TabBar), matching: find.text(tab)),
          findsOneWidget,
          reason: tab);
    }
  });

  testWidgets('shows an empty state as each tab is opened', (tester) async {
    await pumpScreen(tester, const LibraryScreen());

    expect(find.text('No playlists yet'), findsOneWidget);
    for (final (tab, message) in [
      ('Songs', 'No saved songs yet'),
      ('Albums', 'No albums yet'),
      ('Artists', 'No artists yet'),
    ]) {
      await tester.tap(
          find.descendant(of: find.byType(TabBar), matching: find.text(tab)));
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget, reason: tab);
    }
  });
}
