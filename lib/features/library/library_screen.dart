import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/unified.dart';
import '../../shared/providers/platform_providers.dart';
import '../../shared/theme/maybe_colors.dart';
import '../../shared/widgets/maybe_widgets.dart';
import '../../shared/widgets/skeleton_screen.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: DefaultTabController(
          length: 4,
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverToBoxAdapter(
                child: ScreenHeader(
                  title: 'Library',
                  actions: [
                    RoundIconButton(icon: Icons.add_rounded, tooltip: 'New playlist', onPressed: () {}),
                  ],
                ),
              ),
              const SliverToBoxAdapter(child: _Stats()),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(left: 8, top: 12),
                  child: TabBar(
                    isScrollable: true,
                    tabs: [
                      Tab(text: 'Playlists'),
                      Tab(text: 'Songs'),
                      Tab(text: 'Albums'),
                      Tab(text: 'Artists'),
                    ],
                  ),
                ),
              ),
            ],
            body: const TabBarView(
              children: [
                _PlaylistsTab(),
                _TracksTab(),
                _AlbumsTab(),
                _ArtistsTab(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stats extends ConsumerWidget {
  const _Stats();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(librarySummaryProvider);
    Widget cell(String value, String label) => Expanded(
          child: Semantics(
            label: '$value $label',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(color: MaybeColors.fill, borderRadius: BorderRadius.circular(14)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: Theme.of(context).textTheme.headlineMedium),
                  Text(label, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: summary.when(
        data: (s) => Row(children: [
          cell(_n(s.totalPlaylists), 'Playlists'),
          const SizedBox(width: 10),
          cell(_n(s.totalTracks), 'Songs'),
          const SizedBox(width: 10),
          cell(_n(s.totalAlbums), 'Albums'),
        ]),
        loading: () => const Row(children: [
          Expanded(child: ShimmerSkeleton(width: double.infinity, height: 64)),
          SizedBox(width: 10),
          Expanded(child: ShimmerSkeleton(width: double.infinity, height: 64)),
          SizedBox(width: 10),
          Expanded(child: ShimmerSkeleton(width: double.infinity, height: 64)),
        ]),
        error: (_, __) => const SizedBox.shrink(),
      ),
    );
  }

  static String _n(int v) {
    final s = v.toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return out.toString();
  }
}

/// Shared list row: cover, title, service dot + subtitle, optional trailing.
class _Row extends StatelessWidget {
  final String? coverUrl;
  final String seed;
  final String title;
  final String subtitle;
  final Platform platform;
  final bool circle;
  const _Row({
    required this.coverUrl,
    required this.seed,
    required this.title,
    required this.subtitle,
    required this.platform,
    this.circle = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: () {},
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
        child: Row(
          children: [
            CoverArt(url: coverUrl, seed: seed, size: 56, radius: 10, circle: circle),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      ServiceDot(platform),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'More for $title',
              onPressed: () {},
              icon: const Icon(Icons.more_vert_rounded, color: MaybeColors.muted, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _loadingList() => ListView.builder(
      itemCount: 8,
      itemBuilder: (context, index) => const SkeletonListTile(),
    );

Widget _error(WidgetRef ref, ProviderOrFamily provider) => EmptyState(
      icon: Icons.cloud_off_rounded,
      title: "Couldn't load this",
      message: 'Check your connection or reconnect the service.',
      actionLabel: 'Try again',
      onAction: () => ref.invalidate(provider),
    );

Widget _connectPrompt(BuildContext context, String what) => ListView(
      children: [
        EmptyState(
          icon: Icons.library_music_outlined,
          title: 'No $what yet',
          message: 'Connect a service and your $what from every app land here together.',
          actionLabel: 'Connect a service',
          onAction: () => GoRouter.of(context).go('/settings/services'),
        ),
      ],
    );

class _PlaylistsTab extends ConsumerStatefulWidget {
  const _PlaylistsTab();

  @override
  ConsumerState<_PlaylistsTab> createState() => _PlaylistsTabState();
}

class _PlaylistsTabState extends ConsumerState<_PlaylistsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final playlistsAsync = ref.watch(playlistsProvider(0));

    return playlistsAsync.when(
      data: (playlists) {
        if (playlists.isEmpty) {
          return const Center(child: Text('No playlists found'));
        }
        return ListView.builder(
          itemCount: playlists.length,
          itemBuilder: (context, index) {
            final playlist = playlists[index];
            return ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: OptimizedNetworkImage(
                  imageUrl: playlist.coverUrl,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  errorWidget: (context, url, error) => Container(
                    width: 56,
                    height: 56,
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: const Icon(Icons.playlist_play),
                  ),
                ),
              ),
              title: Text(playlist.name),
              subtitle: Text('${playlist.trackCount} tracks'),
              trailing: IconButton(
                icon: const Icon(Icons.more_vert),
                onPressed: () {},
              ),
            );
          },
          loading: _loadingList,
          error: (_, __) => _error(ref, playlistsProvider(0)),
        );
  }
}

class _TracksTab extends ConsumerStatefulWidget {
  const _TracksTab();

  @override
  ConsumerState<_TracksTab> createState() => _TracksTabState();
}

class _TracksTabState extends ConsumerState<_TracksTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ref.watch(savedTracksProvider(0)).when(
          data: (tracks) {
            if (tracks.isEmpty) return _connectPrompt(context, 'saved songs');
            return ListView.builder(
              padding: const EdgeInsets.only(top: 8, bottom: 24),
              itemCount: tracks.length,
              itemBuilder: (context, i) {
                final t = tracks[i];
                return _Row(
                  coverUrl: t.album.coverUrl,
                  seed: t.album.id,
                  title: t.title,
                  subtitle: t.artistNames,
                  platform: t.platform,
                );
              },
    final tracksAsync = ref.watch(savedTracksProvider(0));

    return tracksAsync.when(
      data: (tracks) {
        if (tracks.isEmpty) {
          return const Center(child: Text('No saved tracks'));
        }
        return ListView.builder(
          itemCount: tracks.length,
          itemBuilder: (context, index) {
            final track = tracks[index];
            return ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: OptimizedNetworkImage(
                  imageUrl: track.album.coverUrl,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  errorWidget: (context, url, error) => Container(
                    width: 56,
                    height: 56,
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: const Icon(Icons.music_note),
                  ),
                ),
              ),
              title: Text(track.title),
              subtitle: Text(track.artistNames),
              trailing: IconButton(
                icon: const Icon(Icons.more_vert),
                onPressed: () {},
              ),
            );
          },
          loading: _loadingList,
          error: (_, __) => _error(ref, savedTracksProvider(0)),
        );
  }
}

class _AlbumsTab extends ConsumerStatefulWidget {
  const _AlbumsTab();

  @override
  ConsumerState<_AlbumsTab> createState() => _AlbumsTabState();
}

class _AlbumsTabState extends ConsumerState<_AlbumsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const _grid = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 200,
    childAspectRatio: 0.78,
    crossAxisSpacing: 14,
    mainAxisSpacing: 18,
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final text = Theme.of(context).textTheme;
    return ref.watch(savedAlbumsProvider(0)).when(
          data: (albums) {
            if (albums.isEmpty) return _connectPrompt(context, 'albums');
            return GridView.builder(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              gridDelegate: _grid,
              itemCount: albums.length,
              itemBuilder: (context, i) {
                final album = albums[i];
                final first = album.tracks.isNotEmpty ? album.tracks.first : null;
                final artist = first is UnifiedTrack ? first.artistNames : MaybeColors.platformName(album.platform);
                return LayoutBuilder(
                  builder: (context, c) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CoverArt(url: album.coverUrl, seed: album.id, size: c.maxWidth, radius: 14),
                      const SizedBox(height: 8),
                      Text(album.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleSmall),
                      const SizedBox(height: 2),
                      Row(children: [
                        ServiceDot(album.platform),
                        const SizedBox(width: 6),
                        Expanded(child: Text(artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall)),
                      ]),
                    ],
                  ),
                );
              },
    final albumsAsync = ref.watch(savedAlbumsProvider(0));

    return albumsAsync.when(
      data: (albums) {
        if (albums.isEmpty) {
          return const Center(child: Text('No saved albums'));
        }
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.8,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
          ),
          itemCount: albums.length,
          itemBuilder: (context, index) {
            final album = albums[index];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: OptimizedNetworkImage(
                    imageUrl: album.coverUrl,
                    width: double.infinity,
                    height: 150,
                    fit: BoxFit.cover,
                    errorWidget: (context, url, error) => Container(
                      width: double.infinity,
                      height: 150,
                      color:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: const Icon(Icons.album),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(album.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(album.tracks.first.artistNames,
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            );
          },
          loading: () => GridView.builder(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            gridDelegate: _grid,
            itemCount: 6,
            itemBuilder: (context, index) => const SkeletonAlbumCard(),
          ),
          error: (_, __) => _error(ref, savedAlbumsProvider(0)),
        );
  }
}

class _ArtistsTab extends ConsumerStatefulWidget {
  const _ArtistsTab();

  @override
  ConsumerState<_ArtistsTab> createState() => _ArtistsTabState();
}

class _ArtistsTabState extends ConsumerState<_ArtistsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ref.watch(followedArtistsProvider(0)).when(
          data: (artists) {
            if (artists.isEmpty) return _connectPrompt(context, 'artists');
            return ListView.builder(
              padding: const EdgeInsets.only(top: 8, bottom: 24),
              itemCount: artists.length,
              itemBuilder: (context, i) {
                final a = artists[i];
                return _Row(
                  coverUrl: a.imageUrl,
                  seed: a.id,
                  title: a.name,
                  subtitle: a.genres.isEmpty ? MaybeColors.platformName(a.platform) : a.genres.take(2).join(', '),
                  platform: a.platform,
                  circle: true,
                );
              },
    final artistsAsync = ref.watch(followedArtistsProvider(0));

    return artistsAsync.when(
      data: (artists) {
        if (artists.isEmpty) {
          return const Center(child: Text('No followed artists'));
        }
        return ListView.builder(
          itemCount: artists.length,
          itemBuilder: (context, index) {
            final artist = artists[index];
            return ListTile(
              leading: artist.imageUrl != null
                  ? ClipOval(
                      child: OptimizedNetworkImage(
                        imageUrl: artist.imageUrl!,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                        errorWidget: (context, url, error) => CircleAvatar(
                          child: Text(artist.name[0]),
                        ),
                      ),
                    )
                  : CircleAvatar(
                      child: Text(artist.name[0]),
                    ),
              title: Text(artist.name),
              subtitle: Text(artist.genres.join(', ')),
            );
          },
          loading: _loadingList,
          error: (_, __) => _error(ref, followedArtistsProvider(0)),
        );
  }
}
