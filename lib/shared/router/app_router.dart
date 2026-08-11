import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/home/home_screen.dart';
import '../../features/library/library_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/player/player_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/settings/account_screen.dart';
import '../../features/settings/playback_quality_screen.dart';
import '../../features/settings/connected_services_screen.dart';
import '../../features/settings/notifications_screen.dart';
import '../../features/settings/privacy_screen.dart';
import '../../features/settings/about_screen.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    ShellRoute(
      builder: (context, state, child) {
        return MainShell(child: child);
      },
      routes: [
        GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        GoRoute(path: '/library', builder: (context, state) => const LibraryScreen()),
        GoRoute(path: '/search', builder: (context, state) => const SearchScreen()),
        GoRoute(path: '/settings', builder: (context, state) => const SettingsScreen()),
      ],
    ),
    GoRoute(
      path: '/player/:trackId',
      builder: (context, state) {
        final trackId = state.pathParameters['trackId']!;
        return PlayerScreen(trackId: trackId);
      },
    ),
    GoRoute(
      path: '/settings/account',
      builder: (context, state) => const AccountScreen(),
    ),
    GoRoute(
      path: '/settings/playback-quality',
      builder: (context, state) => const PlaybackQualityScreen(),
    ),
    GoRoute(
      path: '/settings/services',
      builder: (context, state) => const ConnectedServicesScreen(),
    ),
    GoRoute(
      path: '/settings/notifications',
      builder: (context, state) => const NotificationsScreen(),
    ),
    GoRoute(
      path: '/settings/privacy',
      builder: (context, state) => const PrivacyScreen(),
    ),
    GoRoute(
      path: '/settings/about',
      builder: (context, state) => AboutScreen(initialTab: state.uri.queryParameters['tab']),
    ),
  ],
);

class MainShell extends StatefulWidget {
  final Widget child;
  const MainShell({required this.child, super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
    switch (index) {
      case 0: GoRouter.of(context).go('/'); break;
      case 1: GoRouter.of(context).go('/library'); break;
      case 2: GoRouter.of(context).go('/search'); break;
      case 3: GoRouter.of(context).go('/settings'); break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onItemTapped,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.library_music), label: 'Library'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}