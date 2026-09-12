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
  group('App Integration', () {
    testWidgets('app starts on home screen', (tester) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          ShellRoute(
            builder: (context, state, child) => MainShell(child: child),
            routes: [
              GoRoute(
                  path: '/', builder: (context, state) => const HomeScreen()),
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

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            routerConfig: router,
            debugShowCheckedModeBanner: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SoundBridge'), findsOneWidget);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('navigation between main tabs works', (tester) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          ShellRoute(
            builder: (context, state, child) => MainShell(child: child),
            routes: [
              GoRoute(
                  path: '/', builder: (context, state) => const HomeScreen()),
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

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            routerConfig: router,
            debugShowCheckedModeBanner: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();
      expect(find.byType(SearchScreen), findsOneWidget);

      await tester.tap(find.byIcon(Icons.library_music));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
    });
  });

  group('Theme Integration', () {
    testWidgets('app uses Material theme', (tester) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          ShellRoute(
            builder: (context, state, child) => MainShell(child: child),
            routes: [
              GoRoute(
                  path: '/', builder: (context, state) => const HomeScreen()),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            routerConfig: router,
            debugShowCheckedModeBanner: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.theme, isNotNull);
      expect(materialApp.title, 'SoundBridge');
    });
  });
}
