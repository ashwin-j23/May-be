import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maybe/features/home/home_screen.dart';
import 'package:maybe/features/library/library_screen.dart';
import 'package:maybe/features/search/search_screen.dart';
import 'package:maybe/features/settings/settings_screen.dart';
import 'package:maybe/shared/router/app_router.dart';

import '../../helpers/test_app.dart';

GoRouter _router() => GoRouter(
      initialLocation: '/',
      routes: [
        ShellRoute(
          builder: (context, state, child) =>
              MainShell(location: state.uri.path, child: child),
          routes: [
            GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
            GoRoute(
                path: '/library', builder: (_, __) => const LibraryScreen()),
            GoRoute(path: '/search', builder: (_, __) => const SearchScreen()),
            GoRoute(
                path: '/settings', builder: (_, __) => const SettingsScreen()),
          ],
        ),
      ],
    );

Future<void> _pumpShell(WidgetTester tester) async {
  // Phone width, so the shell uses the bottom navigation bar.
  tester.view.physicalSize = const Size(1200, 2580);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: emptyLibraryOverrides(),
      child: MaterialApp.router(routerConfig: _router()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('starts on Home with four destinations', (tester) async {
    await _pumpShell(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('switches screens when tabs are tapped', (tester) async {
    await _pumpShell(tester);

    await _tapTab(tester, 'Library');
    expect(find.byType(LibraryScreen), findsOneWidget);

    await _tapTab(tester, 'Search');
    expect(find.byType(SearchScreen), findsOneWidget);

    await _tapTab(tester, 'Settings');
    expect(find.byType(SettingsScreen), findsOneWidget);

    await _tapTab(tester, 'Home');
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
