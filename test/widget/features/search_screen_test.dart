import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/search/search_screen.dart';

import '../../helpers/test_app.dart';

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('shows the search field, platform filters and empty state',
      (tester) async {
    await pumpScreen(tester, const SearchScreen());

    expect(find.text('Search'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Songs, artists, albums, everywhere'), findsOneWidget);
    expect(find.byType(FilterChip), findsNWidgets(3));
    expect(find.text('Spotify'), findsOneWidget);
    expect(find.text('YouTube Music'), findsOneWidget);
    expect(find.text('Apple Music'), findsOneWidget);
    expect(find.text('Find anything, anywhere'), findsOneWidget);
  });

  testWidgets('shows a clear button once text is entered and clears it',
      (tester) async {
    await pumpScreen(tester, const SearchScreen());
    expect(find.byTooltip('Clear search'), findsNothing);

    await tester.enterText(find.byType(TextField), 'daft punk');
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('daft punk'), findsOneWidget);
    expect(find.byTooltip('Clear search'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('daft punk'), findsNothing);
  });
}
