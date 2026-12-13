import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/home/home_screen.dart';
import '../../features/library/library_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/player/player_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/settings/account_screen.dart';
import '../../features/settings/connected_services_screen.dart';
import '../../features/settings/playback_quality_screen.dart';
import '../../features/settings/notifications_screen.dart';
import '../../features/settings/privacy_screen.dart';
import '../../features/settings/about_screen.dart';
import '../../features/player/mini_player.dart';
import '../../features/group/group_screen.dart';
import '../../core/theme/adaptive_theme_provider.dart';
import '../providers/player_providers.dart';
import '../theme/maybe_colors.dart';
import '../widgets/maybe_widgets.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    ShellRoute(
      builder: (context, state, child) {
        return MainShell(location: state.uri.path, child: child);
      },
      routes: [
        GoRoute(
          path: '/',
          pageBuilder: (context, state) => _tabPage(state, const HomeScreen()),
        ),
        GoRoute(
          path: '/library',
          pageBuilder: (context, state) =>
              _tabPage(state, const LibraryScreen()),
        ),
        GoRoute(
          path: '/search',
          pageBuilder: (context, state) =>
              _tabPage(state, const SearchScreen()),
        ),
        GoRoute(
          path: '/settings',
          pageBuilder: (context, state) =>
              _tabPage(state, const SettingsScreen()),
          routes: [
            GoRoute(
              path: 'account',
              builder: (context, state) => const AccountScreen(),
            ),
            GoRoute(
              path: 'services',
              builder: (context, state) => const ConnectedServicesScreen(),
            ),
            GoRoute(
              path: 'playback-quality',
              builder: (context, state) => const PlaybackQualityScreen(),
            ),
            GoRoute(
              path: 'notifications',
              builder: (context, state) => const NotificationsScreen(),
            ),
            GoRoute(
              path: 'privacy',
              builder: (context, state) => const PrivacyScreen(),
            ),
            GoRoute(
              path: 'about',
              builder: (context, state) => const AboutScreen(),
            ),
          ],
        ),
      ],
    ),
    // Group Speaker. /g/CODE is the path of invite links (web and app).
    GoRoute(
      path: '/group',
      builder: (context, state) => const GroupScreen(),
    ),
    GoRoute(
      path: '/g/:code',
      builder: (context, state) =>
          GroupScreen(initialCode: state.pathParameters['code']),
    ),
    GoRoute(
      path: '/player/:trackId',
      pageBuilder: (context, state) {
        final trackId = state.pathParameters['trackId']!;
        return CustomTransitionPage(
          key: state.pageKey,
          child: PlayerScreen(trackId: trackId),
          // assets/images/README.md: the player opens with a fade.
          transitionDuration: const Duration(milliseconds: 300),
          reverseTransitionDuration: const Duration(milliseconds: 250),
          transitionsBuilder: (context, animation, _, child) {
            final curved = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
                reverseCurve: Curves.easeInCubic);
            return FadeTransition(opacity: curved, child: child);
          },
        );
      },
    ),
  ],
);

// assets/images/README.md: tab switches cross-fade over 150ms.
Page<void> _tabPage(GoRouterState state, Widget child) => CustomTransitionPage(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 150),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      transitionsBuilder: (context, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    );

class _Destination {
  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  const _Destination(this.path, this.label, this.icon, this.selectedIcon);
}

const _destinations = [
  _Destination('/', 'Home', Icons.home_outlined, Icons.home_rounded),
  _Destination('/search', 'Search', Icons.search_rounded, Icons.search_rounded),
  _Destination('/library', 'Library', Icons.library_music_outlined,
      Icons.library_music_rounded),
  _Destination('/settings', 'Settings', Icons.tune_rounded, Icons.tune_rounded),
];

/// App frame: tab bar (or side rail on wide screens), floating mini player,
/// and the hook that re-tints the theme whenever the track changes.
class MainShell extends ConsumerWidget {
  final Widget child;
  final String location;
  const MainShell({required this.child, required this.location, super.key});

  int get _selectedIndex {
    for (var i = _destinations.length - 1; i > 0; i--) {
      if (location.startsWith(_destinations[i].path)) return i;
    }
    return 0;
  }

  void _go(BuildContext context, int index) {
    GoRouter.of(context).go(_destinations[index].path);
  }

  void _openPlayer(BuildContext context, WidgetRef ref) {
    final track = ref.read(currentTrackProvider).valueOrNull;
    GoRouter.of(context).push('/player/${track?.id ?? 'current'}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(currentTrackProvider, (previous, next) {
      final track = next.valueOrNull;
      if (track != null) {
        ref.read(adaptiveThemeProvider).applyTrackTheme(track);
      }
    });

    final miniPlayer = MiniPlayer(onTap: () => _openPlayer(context, ref));
    // Tab switches fade in via _tabPage; [child] is go_router's shell
    // navigator, so it must not be wrapped in an AnimatedSwitcher (two copies
    // of the same navigator would be in the tree mid-fade).
    final body = child;
    final wide = MediaQuery.sizeOf(context).width >= 600;

    if (wide) {
      final extended = MediaQuery.sizeOf(context).width >= 840;
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                extended: extended,
                backgroundColor: MaybeColors.ink,
                selectedIndex: _selectedIndex,
                onDestinationSelected: (i) => _go(context, i),
                indicatorColor: MaybeColors.fill,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: MaybeWordmark(compact: !extended),
                ),
                destinations: [
                  for (final d in _destinations)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: Text(d.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: Column(
                  children: [
                    Expanded(child: body),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: miniPlayer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          miniPlayer,
          DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: MaybeColors.hairline)),
            ),
            child: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => _go(context, i),
              destinations: [
                for (final d in _destinations)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
