import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/search/search_screen.dart';

import '../../helpers/test_app.dart';

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('shows the search field, platform filters and empty state',
      (tester) async {
    await pumpScreen(tester, const SearchScreen());

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Search songs, artists, albums...'), findsOneWidget);
    expect(find.text('Spotify'), findsOneWidget);
    expect(find.text('YouTube Music'), findsOneWidget);
    expect(find.text('Apple Music'), findsOneWidget);
    expect(find.text('Start searching for music'), findsOneWidget);
  });

  testWidgets('shows a clear button once text is entered and clears it',
      (tester) async {
    await pumpScreen(tester, const SearchScreen());
    expect(find.byIcon(Icons.clear), findsNothing);

    await tester.enterText(find.byType(TextField), 'daft punk');
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('daft punk'), findsOneWidget);
    expect(find.byIcon(Icons.clear), findsOneWidget);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('daft punk'), findsNothing);
  });
}
