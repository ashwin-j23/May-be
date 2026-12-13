import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/platform/platform_adapter_factory.dart';
import 'package:maybe/shared/models/unified.dart';

import '../../helpers/fake_platform_adapter.dart';

UnifiedPlaylist _playlist(String id, Platform platform) => UnifiedPlaylist(
      id: id,
      sourceId: id,
      platform: platform,
      name: 'Playlist $id',
      coverUrl: '',
      trackCount: 0,
      isOwner: true,
      collaborative: false,
      lastModified: DateTime(2024, 1, 1),
    );

void main() {
  setUp(() async => PlatformAdapterFactory.logoutAll());

  group('PlatformAdapterFactory', () {
    test('registerAdapter stores the adapter by platform', () {
      final adapter = FakePlatformAdapter();
      PlatformAdapterFactory.registerAdapter(Platform.spotify, adapter);
      expect(
          PlatformAdapterFactory.getAdapter(Platform.spotify), same(adapter));
    });

    test('getAdapter returns null when nothing is registered', () {
      expect(PlatformAdapterFactory.getAdapter(Platform.spotify), isNull);
    });

    test('getAllAdapters returns every registered adapter', () {
      PlatformAdapterFactory.registerAdapter(
          Platform.spotify, FakePlatformAdapter());
      PlatformAdapterFactory.registerAdapter(Platform.youtubeMusic,
          FakePlatformAdapter(platform: Platform.youtubeMusic));
      expect(PlatformAdapterFactory.getAllAdapters(), hasLength(2));
    });

    test('fetchAllPlaylists aggregates playlists across adapters', () async {
      PlatformAdapterFactory.registerAdapter(
        Platform.spotify,
        FakePlatformAdapter(playlists: [_playlist('a', Platform.spotify)]),
      );
      PlatformAdapterFactory.registerAdapter(
        Platform.youtubeMusic,
        FakePlatformAdapter(
          platform: Platform.youtubeMusic,
          playlists: [_playlist('b', Platform.youtubeMusic)],
        ),
      );

      final playlists = await PlatformAdapterFactory.fetchAllPlaylists();
      expect(playlists.map((p) => p.id), ['a', 'b']);
    });

    test('fetchAllSavedTracks aggregates tracks across adapters', () async {
      PlatformAdapterFactory.registerAdapter(
        Platform.spotify,
        FakePlatformAdapter(savedTracks: [fakeTrack(id: '1')]),
      );
      PlatformAdapterFactory.registerAdapter(
        Platform.youtubeMusic,
        FakePlatformAdapter(
          platform: Platform.youtubeMusic,
          savedTracks: [fakeTrack(id: '2', platform: Platform.youtubeMusic)],
        ),
      );

      final tracks = await PlatformAdapterFactory.fetchAllSavedTracks();
      expect(tracks.map((t) => t.id), ['1', '2']);
    });

    test('searchAll skips adapters whose search throws', () async {
      PlatformAdapterFactory.registerAdapter(
        Platform.spotify,
        FakePlatformAdapter(throwOnSearch: true),
      );
      PlatformAdapterFactory.registerAdapter(
        Platform.youtubeMusic,
        FakePlatformAdapter(
          platform: Platform.youtubeMusic,
          searchResults: [fakeTrack(id: 'y')],
        ),
      );

      final results = await PlatformAdapterFactory.searchAll('song');
      expect(results.map((t) => t.id), ['y']);
    });

    test('getAllSuggestions removes duplicates', () async {
      PlatformAdapterFactory.registerAdapter(
        Platform.spotify,
        FakePlatformAdapter(suggestions: ['a', 'b']),
      );
      PlatformAdapterFactory.registerAdapter(
        Platform.youtubeMusic,
        FakePlatformAdapter(
            platform: Platform.youtubeMusic, suggestions: ['b', 'c']),
      );

      final suggestions = await PlatformAdapterFactory.getAllSuggestions('x');
      expect(suggestions, ['a', 'b', 'c']);
    });

    test('logoutAll logs out each adapter and clears the registry', () async {
      final adapter = FakePlatformAdapter();
      PlatformAdapterFactory.registerAdapter(Platform.spotify, adapter);

      await PlatformAdapterFactory.logoutAll();

      expect(adapter.logoutCalls, 1);
      expect(PlatformAdapterFactory.getAllAdapters(), isEmpty);
    });

    test('records and clears refresh timestamps', () async {
      PlatformAdapterFactory.recordRefreshTimestamp('library');
      expect(
          PlatformAdapterFactory.getLastRefreshTimestamp('library'), isNotNull);

      await PlatformAdapterFactory.clearCache();
      expect(PlatformAdapterFactory.getLastRefreshTimestamp('library'), isNull);
    });
  });
}
