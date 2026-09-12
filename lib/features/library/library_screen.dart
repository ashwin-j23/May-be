import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/widgets/optimized_image.dart';
import '../../shared/widgets/skeleton_screen.dart';
import '../../shared/providers/platform_providers.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () {},
          ),
        ],
      ),
      body: DefaultTabController(
        length: 4,
        child: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(icon: Icon(Icons.playlist_play), text: 'Playlists'),
                Tab(icon: Icon(Icons.music_note), text: 'Tracks'),
                Tab(icon: Icon(Icons.album), text: 'Albums'),
                Tab(icon: Icon(Icons.person), text: 'Artists'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _PlaylistsTab(),
                  _TracksTab(),
                  _AlbumsTab(),
                  _ArtistsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
        );
      },
      loading: () => ListView.builder(
        itemCount: 8,
        itemBuilder: (context, index) => const SkeletonListTile(),
      ),
      error: (e, _) => Center(child: Text('Error: $e')),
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
        );
      },
      loading: () => ListView.builder(
        itemCount: 8,
        itemBuilder: (context, index) => const SkeletonListTile(),
      ),
      error: (e, _) => Center(child: Text('Error: $e')),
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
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
        );
      },
      loading: () => GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.8,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: 6,
        itemBuilder: (context, index) => const SkeletonAlbumCard(),
      ),
      error: (e, _) => Center(child: Text('Error: $e')),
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
        );
      },
      loading: () => ListView.builder(
        itemCount: 8,
        itemBuilder: (context, index) => const SkeletonListTile(),
      ),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }
}
