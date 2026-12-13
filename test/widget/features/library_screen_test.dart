import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/library/library_screen.dart';

import '../../helpers/test_app.dart';

Finder _tab(String label) =>
    find.descendant(of: find.byType(TabBar), matching: find.text(label));

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('shows the title, counts and four library tabs', (tester) async {
    await pumpScreen(tester, const LibraryScreen());

    expect(find.text('Library'), findsOneWidget);
    expect(find.byType(Tab), findsNWidgets(4));
    for (final label in ['Playlists', 'Songs', 'Albums', 'Artists']) {
      expect(_tab(label), findsOneWidget, reason: label);
    }
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
  });

  testWidgets('shows empty states as each tab is opened', (tester) async {
    await pumpScreen(tester, const LibraryScreen());
    expect(find.text('No playlists yet'), findsOneWidget);

    for (final (tab, message) in [
      ('Songs', 'No saved songs yet'),
      ('Albums', 'No albums yet'),
      ('Artists', 'No artists yet'),
    ]) {
      await tester.tap(_tab(tab));
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget, reason: tab);
    }
  });
}
