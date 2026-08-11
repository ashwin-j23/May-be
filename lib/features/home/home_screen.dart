import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/providers/platform_providers.dart';
import '../../shared/models/unified.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recommendationsAsync = ref.watch(recommendationsProvider);
    final playlistsAsync = ref.watch(playlistsProvider(0));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Good ${_getGreeting()},',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            Text(
              'Welcome to SoundBridge',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => GoRouter.of(context).go('/settings'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(recentlyPlayedProvider);
          ref.invalidate(recommendationsProvider);
          ref.invalidate(playlistsProvider(0));
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
            const SizedBox(height: 16),

            _buildSectionHeader(context, 'Recently Played'),
            const SizedBox(height: 12),
            _RecentlyPlayedSection(playlistsAsync: playlistsAsync),
            const SizedBox(height: 32),

            _buildSectionHeader(context, 'Recommended For You'),
            const SizedBox(height: 12),
            _RecommendationsSection(recommendationsAsync: recommendationsAsync),
            const SizedBox(height: 32),

            _buildSectionHeader(context, 'Quick Access'),
            const SizedBox(height: 12),
            _QuickAccessSection(playlistsAsync: playlistsAsync),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'morning';
    if (hour < 17) return 'afternoon';
    return 'evening';
  }
}

class _RecentlyPlayedSection extends ConsumerWidget {
  final AsyncValue<List<UnifiedPlaylist>> playlistsAsync;

  const _RecentlyPlayedSection({required this.playlistsAsync});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentlyPlayedAsync = ref.watch(recentlyPlayedProvider);

    return recentlyPlayedAsync.when(
      data: (tracks) {
        if (tracks.isEmpty) {
          return _EmptyState(
            icon: Icons.history,
            message: 'No recently played tracks yet. Start listening!',
          );
        }
        return SizedBox(
          height: 180,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: tracks.length,
            itemBuilder: (context, index) {
              final track = tracks[index];
              return _TrackCard(
                track: track,
                onTap: () => GoRouter.of(context).go('/player/${track.id}'),
              );
            },
          ),
        );
      },
      loading: () => const SizedBox(
        height: 180,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => _EmptyState(
        icon: Icons.error_outline,
        message: 'Could not load recently played: $e',
      ),
    );
  }
}

class _RecommendationsSection extends ConsumerWidget {
  final AsyncValue<List<UnifiedTrack>> recommendationsAsync;

  const _RecommendationsSection({required this.recommendationsAsync});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return recommendationsAsync.when(
      data: (tracks) {
        if (tracks.isEmpty) {
          return _EmptyState(
            icon: Icons.recommend,
            message: 'Connect a service to get recommendations',
          );
        }
        return SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: tracks.length,
            itemBuilder: (context, index) {
              final track = tracks[index];
              return _RecommendationCard(
                track: track,
                onTap: () => GoRouter.of(context).go('/player/${track.id}'),
              );
            },
          ),
        );
      },
      loading: () => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => _EmptyState(
        icon: Icons.error_outline,
        message: 'Could not load recommendations: $e',
      ),
    );
  }
}

class _QuickAccessSection extends ConsumerWidget {
  final AsyncValue<List<UnifiedPlaylist>> playlistsAsync;

  const _QuickAccessSection({required this.playlistsAsync});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.6,
      children: [
        _QuickAccessCard(
          icon: Icons.playlist_play,
          label: 'Playlists',
          color: Theme.of(context).colorScheme.primaryContainer,
          onTap: () => GoRouter.of(context).go('/library'),
        ),
        _QuickAccessCard(
          icon: Icons.favorite,
          label: 'Liked Songs',
          color: Theme.of(context).colorScheme.secondaryContainer,
          onTap: () {
            GoRouter.of(context).go('/library');
            DefaultTabController.of(context).animateTo(1);
          },
        ),
        _QuickAccessCard(
          icon: Icons.album,
          label: 'Albums',
          color: Theme.of(context).colorScheme.tertiaryContainer,
          onTap: () {
            GoRouter.of(context).go('/library');
            DefaultTabController.of(context).animateTo(2);
          },
        ),
        _QuickAccessCard(
          icon: Icons.person,
          label: 'Artists',
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          onTap: () {
            GoRouter.of(context).go('/library');
            DefaultTabController.of(context).animateTo(3);
          },
        ),
      ],
    );
  }
}

class _TrackCard extends StatelessWidget {
  final UnifiedTrack track;
  final VoidCallback onTap;

  const _TrackCard({required this.track, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 140,
        margin: const EdgeInsets.only(right: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  track.album.coverUrl,
                  width: 140,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 140,
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: Icon(Icons.music_note, color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              track.title,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              track.artistNames,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  final UnifiedTrack track;
  final VoidCallback onTap;

  const _RecommendationCard({required this.track, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 160,
        margin: const EdgeInsets.only(right: 12),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        track.album.coverUrl,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: double.infinity,
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: Icon(Icons.music_note, color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    track.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    track.artistNames,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAccessCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAccessCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: color,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: theme.colorScheme.onSurface),
              const SizedBox(width: 12),
              Text(
                label,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const Spacer(),
              Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 140,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 40, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}