import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/unified.dart';
import '../../shared/providers/platform_providers.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/maybe_colors.dart';
import '../../shared/widgets/maybe_widgets.dart';
import '../../shared/widgets/skeleton_screen.dart';

/// Which services the home feed shows. null = all.
final homeServiceFilterProvider = StateProvider<Platform?>((ref) => null);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistsProvider(0));
    final filter = ref.watch(homeServiceFilterProvider);
    final accent = Theme.of(context).colorScheme.primary;

    List<UnifiedPlaylist> filtered(List<UnifiedPlaylist> all) =>
        filter == null ? all : all.where((p) => p.platform == filter).toList();

    return Scaffold(
      body: Stack(
        children: [
          // Warm glow in the corner, tinted by the current accent.
          Positioned(
            left: -140,
            top: -180,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 800),
                width: 520,
                height: 440,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [
                    accent.withValues(alpha: 0.26),
                    accent.withValues(alpha: 0),
                  ]),
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(librarySummaryProvider);
                ref.invalidate(playlistsProvider(0));
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
                      child: Row(
                        children: [
                          const Expanded(
                              child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: MaybeWordmark())),
                          RoundIconButton(
                            icon: Icons.speaker_group_outlined,
                            tooltip: 'Group speaker',
                            onPressed: () =>
                                GoRouter.of(context).push('/group'),
                          ),
                          const SizedBox(width: 8),
                          RoundIconButton(
                            icon: Icons.link_rounded,
                            tooltip: 'Connected services',
                            onPressed: () =>
                                GoRouter.of(context).go('/settings/services'),
                          ),
                          const SizedBox(width: 8),
                          RoundIconButton(
                            icon: Icons.person_outline_rounded,
                            tooltip: 'Account',
                            onPressed: () =>
                                GoRouter.of(context).go('/settings/account'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(child: _Greeting(accent: accent)),
                  SliverToBoxAdapter(
                    child: _ServiceFilter(
                      selected: filter,
                      onSelected: (p) => ref
                          .read(homeServiceFilterProvider.notifier)
                          .state = p,
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 28)),
                  ...playlistsAsync.when(
                    data: (all) {
                      final playlists = filtered(all);
                      if (playlists.isEmpty) {
                        return [
                          SliverToBoxAdapter(
                            child: EmptyState(
                              icon: Icons.link_rounded,
                              title: filter == null
                                  ? 'Bring your music in'
                                  : 'Nothing here yet',
                              message: filter == null
                                  ? 'Connect Spotify, YouTube Music or Apple Music and your playlists show up here, side by side.'
                                  : 'No playlists from ${MaybeColors.platformName(filter)} yet.',
                              actionLabel:
                                  filter == null ? 'Connect a service' : null,
                              onAction: () =>
                                  GoRouter.of(context).go('/settings/services'),
                            ),
                          ),
                        ];
                      }
                      return [
                        const SliverToBoxAdapter(
                            child: SectionHeader('Jump back in')),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          sliver: SliverGrid(
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 260,
                              mainAxisExtent: 56,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (context, i) =>
                                  _QuickTile(playlist: playlists[i]),
                              childCount: playlists.length.clamp(0, 6),
                            ),
                          ),
                        ),
                        const SliverToBoxAdapter(child: SizedBox(height: 28)),
                        SliverToBoxAdapter(
                          child: SectionHeader(
                            'Your playlists',
                            actionLabel: 'See all',
                            onAction: () => GoRouter.of(context).go('/library'),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: 196,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              itemCount: playlists.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 14),
                              itemBuilder: (context, i) =>
                                  _PlaylistCard(playlist: playlists[i]),
                            ),
                          ),
                        ),
                      ];
                    },
                    loading: () => [
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 260,
                            mainAxisExtent: 56,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, i) => const ShimmerSkeleton(
                                width: double.infinity, height: 56),
                            childCount: 4,
                          ),
                        ),
                      ),
                    ],
                    error: (e, _) => [
                      SliverToBoxAdapter(
                        child: EmptyState(
                          icon: Icons.cloud_off_rounded,
                          title: "Couldn't load your music",
                          message:
                              'Check your connection or reconnect the service, then pull down to try again.',
                          actionLabel: 'Try again',
                          onAction: () => ref.invalidate(playlistsProvider(0)),
                        ),
                      ),
                    ],
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  final Color accent;
  const _Greeting({required this.accent});

  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday'
  ];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final hour = now.hour;
    final part = hour < 12
        ? 'morning'
        : (hour < 17 ? 'afternoon' : (hour < 22 ? 'evening' : 'night'));
    final (lead, word) = switch (part) {
      'morning' => ('Something ', 'bright'),
      'afternoon' => ('Keep it ', 'moving'),
      'evening' => ('Something ', 'soft'),
      _ => ('Something ', 'slow'),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${_days[now.weekday - 1]} $part'.toUpperCase(),
              style: MaybeText.eyebrow),
          const SizedBox(height: 6),
          Semantics(
            header: true,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: lead),
                TextSpan(
                    text: word,
                    style:
                        TextStyle(fontStyle: FontStyle.italic, color: accent)),
                const TextSpan(text: ',\nmaybe?'),
              ]),
              style: const TextStyle(
                fontFamily: MaybeFonts.serif,
                fontSize: 38,
                height: 42 / 38,
                letterSpacing: -0.4,
                color: MaybeColors.paper,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceFilter extends StatelessWidget {
  final Platform? selected;
  final ValueChanged<Platform?> onSelected;
  const _ServiceFilter({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final options = <Platform?>[
      null,
      Platform.spotify,
      Platform.youtubeMusic,
      Platform.appleMusic
    ];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final p = options[i];
          final isSelected = p == selected;
          final label =
              p == null ? 'All' : MaybeColors.platformName(p).split(' ').first;
          return ChoiceChip(
            selected: isSelected,
            onSelected: (_) => onSelected(p),
            avatar: p == null ? null : ServiceDot(p),
            avatarBoxConstraints:
                const BoxConstraints.tightFor(width: 14, height: 14),
            labelPadding: EdgeInsets.only(left: p == null ? 8 : 6, right: 8),
            label: Text(label),
            labelStyle: TextStyle(
              fontFamily: MaybeFonts.sans,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isSelected ? MaybeColors.ink : MaybeColors.paper,
            ),
            side: BorderSide(
                color: isSelected ? MaybeColors.paper : MaybeColors.chipBorder),
          );
        },
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  final UnifiedPlaylist playlist;
  const _QuickTile({required this.playlist});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MaybeColors.fill,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => GoRouter.of(context).go('/library'),
        child: Row(
          children: [
            CoverArt(
                url: playlist.coverUrl, seed: playlist.id, size: 56, radius: 0),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                playlist.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

class _PlaylistCard extends StatelessWidget {
  final UnifiedPlaylist playlist;
  const _PlaylistCard({required this.playlist});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SizedBox(
      width: 136,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => GoRouter.of(context).go('/library'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CoverArt(
                url: playlist.coverUrl,
                seed: playlist.id,
                size: 136,
                radius: 16),
            const SizedBox(height: 8),
            Text(playlist.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall),
            const SizedBox(height: 2),
            Row(
              children: [
                ServiceDot(playlist.platform),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${playlist.trackCount} songs',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
