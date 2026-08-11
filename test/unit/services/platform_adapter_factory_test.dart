import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/core/platform/platform_adapter_factory.dart';
import 'package:soundbridge/core/platform/spotify_adapter.dart';
import 'package:soundbridge/core/platform/youtube_music_adapter.dart';
import 'package:soundbridge/core/platform/apple_music_adapter.dart';
import 'package:soundbridge/shared/models/unified.dart';
import 'package:soundbridge/core/auth/token_vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  group('PlatformAdapterFactory', () {
    test('registerAdapter stores adapter', () {
      final vault = TokenVault(const FlutterSecureStorage());
      final adapter = SpotifyAdapter(vault);
      PlatformAdapterFactory.registerAdapter(Platform.spotify, adapter);

      final result = PlatformAdapterFactory.getAdapter(Platform.spotify);
      expect(result, isA<SpotifyAdapter>());
    });

    test('getAdapter returns null when not registered', () {
      final result = PlatformAdapterFactory.getAdapter(Platform.spotify);
      expect(result, isNull);
    });

    test('getAllAdapters returns all registered adapters', () {
      final vault = TokenVault(const FlutterSecureStorage());
      PlatformAdapterFactory.registerAdapter(Platform.spotify, SpotifyAdapter(vault));
      PlatformAdapterFactory.registerAdapter(Platform.youtubeMusic, YouTubeMusicAdapter(vault));

      final adapters = PlatformAdapterFactory.getAllAdapters();
      expect(adapters.length, 2);
    });

    test('fetchAllPlaylists aggregates from all adapters', () async {
      final vault = TokenVault(const FlutterSecureStorage());
      PlatformAdapterFactory.registerAdapter(Platform.spotify, SpotifyAdapter(vault));
      PlatformAdapterFactory.registerAdapter(Platform.youtubeMusic, YouTubeMusicAdapter(vault));

      final playlists = await PlatformAdapterFactory.fetchAllPlaylists();
      expect(playlists, isA<List<UnifiedPlaylist>>());
    });

    test('fetchAllSavedTracks aggregates from all adapters', () async {
      final vault = TokenVault(const FlutterSecureStorage());
      PlatformAdapterFactory.registerAdapter(Platform.spotify, SpotifyAdapter(vault));
      PlatformAdapterFactory.registerAdapter(Platform.youtubeMusic, YouTubeMusicAdapter(vault));

      final tracks = await PlatformAdapterFactory.fetchAllSavedTracks();
      expect(tracks, isA<List<UnifiedTrack>>());
    });

    test('logoutAll clears adapters', () async {
      final vault = TokenVault(const FlutterSecureStorage());
      PlatformAdapterFactory.registerAdapter(Platform.spotify, SpotifyAdapter(vault));
      expect(PlatformAdapterFactory.getAllAdapters().length, 1);

      await PlatformAdapterFactory.logoutAll();
      expect(PlatformAdapterFactory.getAllAdapters().length, 0);
    });
  });
}
