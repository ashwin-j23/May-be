import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:maybe/shared/router/app_router.dart';
import 'package:maybe/features/home/home_screen.dart';
import 'package:maybe/features/library/library_screen.dart';
import 'package:maybe/features/search/search_screen.dart';
import 'package:maybe/features/settings/settings_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GoRouter router;

  setUp(() {
    router = GoRouter(
      initialLocation: '/',
      routes: [
        ShellRoute(
          builder: (context, state, child) => MainShell(child: child),
          routes: [
            GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
            GoRoute(
                path: '/library',
                builder: (context, state) => const LibraryScreen()),
            GoRoute(
                path: '/search',
                builder: (context, state) => const SearchScreen()),
            GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen()),
          ],
        ),
      ],
    );
  });

  Widget buildTestApp(Widget child) {
    return ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        title: 'SoundBridge',
        debugShowCheckedModeBanner: false,
      ),
    );
  }

  group('MainShell', () {
    testWidgets('renders bottom navigation with 4 destinations',
        (tester) async {
      await tester.pumpWidget(buildTestApp(const HomeScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byIcon(Icons.home), findsOneWidget);
      expect(find.byIcon(Icons.library_music), findsOneWidget);
      expect(find.byIcon(Icons.search), findsOneWidget);
      expect(find.byIcon(Icons.settings), findsOneWidget);
    });

    testWidgets('navigates to library when tab tapped', (tester) async {
      await tester.pumpWidget(buildTestApp(const HomeScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.library_music));
      await tester.pumpAndSettle();

      expect(find.text('Library'), findsOneWidget);
    });

    testWidgets('navigates to search when tab tapped', (tester) async {
      await tester.pumpWidget(buildTestApp(const HomeScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();

      expect(find.text('Search'), findsOneWidget);
    });

    testWidgets('navigates to settings when tab tapped', (tester) async {
      await tester.pumpWidget(buildTestApp(const HomeScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
    });
  });

  group('HomeScreen', () {
    testWidgets('renders greeting and stat cards', (tester) async {
      await tester.pumpWidget(buildTestApp(const HomeScreen()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Good'), findsOneWidget);
      expect(find.text('Playlists'), findsOneWidget);
      expect(find.text('Tracks'), findsOneWidget);
      expect(find.text('Albums'), findsOneWidget);
    });

    testWidgets('shows recently played section', (tester) async {
      await tester.pumpWidget(buildTestApp(const HomeScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Recently Played'), findsOneWidget);
      expect(find.text('No recently played tracks yet. Play something!'),
          findsOneWidget);
    });

    testWidgets('shows your playlists section', (tester) async {
      await tester.pumpWidget(buildTestApp(const HomeScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Your Playlists'), findsOneWidget);
    });

    testWidgets('app bar contains settings icon', (tester) async {
      await tester.pumpWidget(buildTestApp(const HomeScreen()));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.settings), findsOneWidget);
    });
  });

  group('LibraryScreen', () {
    testWidgets('renders tab bar with 4 tabs', (tester) async {
      await tester.pumpWidget(buildTestApp(const LibraryScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Playlists'), findsOneWidget);
      expect(find.text('Tracks'), findsOneWidget);
      expect(find.text('Albums'), findsOneWidget);
      expect(find.text('Artists'), findsOneWidget);
    });

    testWidgets('shows empty state for playlists tab', (tester) async {
      await tester.pumpWidget(buildTestApp(const LibraryScreen()));
      await tester.pumpAndSettle();

      expect(find.text('No playlists found'), findsOneWidget);
    });

    testWidgets('shows filter icon in app bar', (tester) async {
      await tester.pumpWidget(buildTestApp(const LibraryScreen()));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.filter_list), findsOneWidget);
    });
  });

  group('SearchScreen', () {
    testWidgets('renders search field', (tester) async {
      await tester.pumpWidget(buildTestApp(const SearchScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Search songs, artists, albums...'), findsOneWidget);
    });

    testWidgets('shows initial empty state', (tester) async {
      await tester.pumpWidget(buildTestApp(const SearchScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Start searching for music'), findsOneWidget);
    });

    testWidgets('entering text triggers search state', (tester) async {
      await tester.pumpWidget(buildTestApp(const SearchScreen()));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'test query');
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('No results found'), findsOneWidget);
    });

    testWidgets('clear button appears when text is entered', (tester) async {
      await tester.pumpWidget(buildTestApp(const SearchScreen()));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'test');
      await tester.pump();

      expect(find.byIcon(Icons.clear), findsOneWidget);
    });
  });

  group('SettingsScreen', () {
    testWidgets('renders connected services section', (tester) async {
      await tester.pumpWidget(buildTestApp(const SettingsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Connected Services'), findsOneWidget);
      expect(find.text('Spotify'), findsOneWidget);
      expect(find.text('YouTube Music'), findsOneWidget);
      expect(find.text('Apple Music'), findsOneWidget);
    });

    testWidgets('renders playback quality section', (tester) async {
      await tester.pumpWidget(buildTestApp(const SettingsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Playback Quality'), findsOneWidget);
      expect(find.text('Streaming Quality'), findsOneWidget);
    });

    testWidgets('renders storage section', (tester) async {
      await tester.pumpWidget(buildTestApp(const SettingsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Storage'), findsOneWidget);
      expect(find.text('Used Space'), findsOneWidget);
    });

    testWidgets('renders appearance section', (tester) async {
      await tester.pumpWidget(buildTestApp(const SettingsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Theme'), findsOneWidget);
    });

    testWidgets('shows connect button when not connected', (tester) async {
      await tester.pumpWidget(buildTestApp(const SettingsScreen()));
      await tester.pumpAndSettle();

      final connectButtons = find.widgetWithText(ElevatedButton, 'Connect');
      expect(connectButtons, findsAtLeastNWidgets(2));
    });

    testWidgets('renders support section', (tester) async {
      await tester.pumpWidget(buildTestApp(const SettingsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Support SoundBridge'), findsOneWidget);
      expect(find.text('Become a Supporter'), findsOneWidget);
    });

    testWidgets('renders about section with version', (tester) async {
      await tester.pumpWidget(buildTestApp(const SettingsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Version'), findsOneWidget);
      expect(find.text('1.0.0'), findsOneWidget);
    });
  });
}
