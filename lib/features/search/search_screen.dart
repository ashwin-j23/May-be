import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'search_providers.dart';
import '../../shared/models/unified.dart';
import '../../shared/widgets/maybe_widgets.dart';
import '../../shared/theme/maybe_colors.dart';
import '../../shared/theme/app_theme.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _searchController = TextEditingController();
  Timer? _debounceTimer;
  static const _debounceDuration = Duration(milliseconds: 300);

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDuration, () {
      ref.read(searchQueryProvider.notifier).state = query;
      if (query.trim().isNotEmpty) {
        ref.invalidate(searchResultsProvider(query));
        ref.invalidate(searchSuggestionsProvider(query));
        ref.invalidate(searchSuggestionsHistoryProvider(query));
      }
    });
  }

  void _onSearchSubmitted(String query) {
    if (query.trim().isEmpty) return;
    _searchController.text = query;
    addRecentSearch(ref, query);
    ref.read(searchQueryProvider.notifier).state = query;
    ref.invalidate(searchResultsProvider(query));
    FocusScope.of(context).unfocus();
  }

  void _clearSearch() {
    _searchController.clear();
    ref.read(searchQueryProvider.notifier).state = '';
    ref.invalidate(searchResultsProvider);
    ref.invalidate(searchSuggestionsProvider);
    ref.invalidate(searchSuggestionsHistoryProvider);
  }

  void _togglePlatform(Platform platform) {
    final current = ref.read(selectedPlatformsProvider);
    final updated = Set<Platform>.from(current);
    if (updated.contains(platform)) {
      updated.remove(platform);
    } else {
      updated.add(platform);
    }
    ref.read(selectedPlatformsProvider.notifier).state = updated;
    final query = ref.read(searchQueryProvider);
    if (query.trim().isNotEmpty) {
      ref.invalidate(searchResultsProvider(query));
    }
  }

  void _onRecentSearchTap(String query) {
    _searchController.text = query;
    addRecentSearch(ref, query);
    ref.read(searchQueryProvider.notifier).state = query;
    ref.invalidate(searchResultsProvider(query));
    FocusScope.of(context).unfocus();
  }

  void _removeRecentSearch(String query) {
    final recent = ref.read(recentSearchesProvider);
    ref.read(recentSearchesProvider.notifier).state =
        recent.where((s) => s != query).toList();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    final recentSearches = ref.watch(recentSearchesProvider);
    final selectedPlatforms = ref.watch(selectedPlatformsProvider);
    final resultsAsync = query.trim().isNotEmpty
        ? ref.watch(searchResultsProvider(query))
        : null;
    final suggestionsAsync = query.trim().isNotEmpty
        ? ref.watch(searchSuggestionsProvider(query))
        : null;
    final historySuggestionsAsync = query.trim().isNotEmpty
        ? ref.watch(searchSuggestionsHistoryProvider(query))
        : null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
      appBar: AppBar(
        title:
            const Text('Search', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
      ),
      body: Column(
        children: [
          const ScreenHeader(title: 'Search'),
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Songs, artists, albums, everywhere',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _clearSearch,
                      )
                    : null,
                filled: true,
                fillColor:
                    Theme.of(context).colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
              textInputAction: TextInputAction.search,
              onChanged: _onQueryChanged,
              onSubmitted: _onSearchSubmitted,
            ),
          ),

          // Platform Filter Chips
          _PlatformFilterChips(
            selectedPlatforms: selectedPlatforms,
            onToggle: _togglePlatform,
          ),

          const SizedBox(height: 16),

          // Content
          Expanded(
            child: _buildContent(
              context,
              ref,
              query,
              recentSearches,
              resultsAsync,
              suggestionsAsync,
              historySuggestionsAsync,
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    String query,
    List<String> recentSearches,
    AsyncValue<List<UnifiedTrack>>? resultsAsync,
    AsyncValue<List<String>>? suggestionsAsync,
    AsyncValue<List<String>>? historySuggestionsAsync,
  ) {
    // Initial state (no query)
    if (query.isEmpty) {
      return _buildInitialState(context, recentSearches);
    }

    // Show suggestions and history while results load
    return CustomScrollView(
      slivers: [
        // Suggestions from API
        if (suggestionsAsync != null)
          SliverToBoxAdapter(
            child: suggestionsAsync.when(
              data: (suggestions) => suggestions.isNotEmpty
                  ? _buildSuggestionsSection(
                      context, 'Suggestions', suggestions, ref)
                  : const SizedBox.shrink(),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ),

        // History suggestions
        if (historySuggestionsAsync != null)
          SliverToBoxAdapter(
            child: historySuggestionsAsync.when(
              data: (suggestions) => suggestions.isNotEmpty
                  ? _buildSuggestionsSection(
                      context, 'Recent', suggestions, ref)
                  : const SizedBox.shrink(),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ),

        // Results
        if (resultsAsync != null)
          resultsAsync.when(
            data: (results) => _buildResultsList(context, ref, results),
            loading: () => const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => SliverFillRemaining(
              child: _buildErrorState(context, error),
            ),
          )
        else
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  Widget _buildInitialState(BuildContext context, List<String> recentSearches) {
    if (recentSearches.isEmpty) {
      return const EmptyState(
        icon: Icons.search_rounded,
        title: 'Find anything, anywhere',
        message: 'One search across Spotify, YouTube Music and Apple Music.',
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search,
              size: 64,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Start searching for music',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Search across Spotify, YouTube Music, and Apple Music',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Searches',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            if (recentSearches.isNotEmpty)
              TextButton.icon(
                onPressed: () {
                  ref.read(recentSearchesProvider.notifier).state = [];
                },
                icon: const Icon(Icons.clear_all, size: 16),
                label: const Text('Clear all'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: recentSearches
              .map((q) => _RecentSearchChip(
                    query: q,
                    onTap: () => _onRecentSearchTap(q),
                    onDelete: () => _removeRecentSearch(q),
                  ))
              .toList(),
        ),
        const SizedBox(height: 24),
        _buildTrendingSection(context),
      ],
    );
  }

  Widget _buildTrendingSection(BuildContext context) {
    final trending = [
      'Top hits 2024',
      'Chill lo-fi beats',
      'Workout motivation',
      'Late night jazz',
      'Indie folk essentials',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Trending',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 8),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: trending.length,
          separatorBuilder: (_, __) => const Divider(height: 1, indent: 56),
          itemBuilder: (context, index) {
            return ListTile(
              title: Text(trending[index]),
              leading: Icon(
                Icons.trending_up,
                color: Theme.of(context).colorScheme.primary,
              ),
              onTap: () => _onRecentSearchTap(trending[index]),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSuggestionsSection(
    BuildContext context,
    String title,
    List<String> suggestions,
    WidgetRef ref,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: suggestions.length,
          separatorBuilder: (_, __) => const Divider(height: 1, indent: 56),
          itemBuilder: (context, index) {
            return ListTile(
              title: Text(suggestions[index]),
              leading: Icon(
                Icons.search,
                size: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              onTap: () {
                _searchController.text = suggestions[index];
                addRecentSearch(ref, suggestions[index]);
                ref.read(searchQueryProvider.notifier).state =
                    suggestions[index];
                ref.invalidate(searchResultsProvider(suggestions[index]));
                FocusScope.of(context).unfocus();
              },
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            );
          },
        ),
      ],
    );
  }

  Widget _buildResultsList(
      BuildContext context, WidgetRef ref, List<UnifiedTrack> results) {
    if (results.isEmpty) {
      return SliverFillRemaining(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.search_off,
                size: 64,
                color: Theme.of(context)
                    .colorScheme
                    .onSurfaceVariant
                    .withValues(alpha: 0.5),
              ),
              const SizedBox(height: 16),
              Text(
                'No results found',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Try a different search term or adjust platform filters',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return SliverList.separated(
      itemCount: results.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
      itemBuilder: (context, index) {
        final track = results[index];
        return _TrackResultTile(
          track: track,
          onTap: () {
            // Navigate to player
            context.push('/player/${track.id}');
          },
        );
      },
    );
  }

  Widget _buildErrorState(BuildContext context, Object error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.wifi_off_rounded,
            size: 64,
            color: Theme.of(context)
                .colorScheme
                .onSurfaceVariant
                .withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            'Something went wrong',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Please check your connection and try again',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () {
              final query = ref.read(searchQueryProvider);
              if (query.isNotEmpty) {
                ref.invalidate(searchResultsProvider(query));
              }
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _PlatformFilterChips extends StatelessWidget {
  final Set<Platform> selectedPlatforms;
  final ValueChanged<Platform> onToggle;

  const _PlatformFilterChips({
    required this.selectedPlatforms,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    const platforms = [Platform.spotify, Platform.youtubeMusic, Platform.appleMusic];
    final platforms = [
      (Platform.spotify, 'Spotify', const Color(0xFF1DB954), Icons.music_note),
      (
        Platform.youtubeMusic,
        'YouTube Music',
        const Color(0xFFFF0000),
        Icons.play_circle_filled
      ),
      (
        Platform.appleMusic,
        'Apple Music',
        const Color(0xFFFC3C44),
        Icons.music_note
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (final p in platforms)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Builder(builder: (context) {
                final isSelected = selectedPlatforms.contains(p);
                return FilterChip(
                  selected: isSelected,
                  onSelected: (_) => onToggle(p),
                  avatar: ServiceDot(p),
                  avatarBoxConstraints: const BoxConstraints.tightFor(width: 14, height: 14),
                  labelPadding: const EdgeInsets.only(left: 6, right: 8),
                  label: Text(MaybeColors.platformName(p)),
                  labelStyle: TextStyle(
                    fontFamily: MaybeFonts.sans,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: isSelected ? MaybeColors.ink : MaybeColors.muted,
                  ),
                  side: BorderSide(color: isSelected ? MaybeColors.paper : MaybeColors.chipBorder),
                );
              }),
        children: platforms.map((platform) {
          final (p, name, color, icon) = platform;
          final isSelected = selectedPlatforms.contains(p);
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(name),
              avatar: CircleAvatar(
                radius: 10,
                backgroundColor: color,
                child: Icon(icon, size: 12, color: Colors.white),
              ),
              selected: isSelected,
              onSelected: (_) => onToggle(p),
              selectedColor: color.withValues(alpha: 0.2),
              checkmarkColor: color,
              showCheckmark: true,
              labelStyle: TextStyle(
                color: isSelected
                    ? color
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
              side: BorderSide(
                color:
                    isSelected ? color : Theme.of(context).colorScheme.outline,
              ),
              backgroundColor:
                  Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
        ],
      ),
    );
  }
}

class _RecentSearchChip extends StatelessWidget {
  final String query;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _RecentSearchChip({
    required this.query,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              Icons.history,
              size: 16,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            onPressed: onTap,
            padding: const EdgeInsets.only(left: 8),
            constraints: const BoxConstraints(),
            visualDensity: VisualDensity.compact,
          ),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                query,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            onPressed: onDelete,
            padding: const EdgeInsets.only(right: 8),
            constraints: const BoxConstraints(),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _TrackResultTile extends StatelessWidget {
  final UnifiedTrack track;
  final VoidCallback? onTap;

  const _TrackResultTile({
    required this.track,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
        child: Row(
          children: [
            CoverArt(url: track.album.coverUrl, seed: track.album.id, size: 52, radius: 8),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      ServiceDot(track.platform),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${track.artistNames} · ${_formatDuration(track.durationMs)}',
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
          ],
        ),
      ),
    );
  }

  String _formatDuration(int ms) {
    final duration = Duration(milliseconds: ms);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}

class _PlatformBadge extends StatelessWidget {
  final Platform platform;

  const _PlatformBadge({required this.platform});

  @override
  Widget build(BuildContext context) {
    final color = _platformColor(context, platform);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 0.5),
      ),
      child: Text(
        _platformName(platform),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  static Color _platformColor(BuildContext context, Platform platform) {
    switch (platform) {
      case Platform.spotify:
        return const Color(0xFF1DB954);
      case Platform.youtubeMusic:
        return const Color(0xFFFF0000);
      case Platform.appleMusic:
        return const Color(0xFFFC3C44);
      default:
        return Theme.of(context).colorScheme.primary;
    }
  }

  static String _platformName(Platform platform) {
    switch (platform) {
      case Platform.spotify:
        return 'Spotify';
      case Platform.youtubeMusic:
        return 'YouTube Music';
      case Platform.appleMusic:
        return 'Apple Music';
      default:
        return 'Unknown';
    }
  }
}
