import '../../shared/models/unified.dart';
import 'platform_adapter.dart';
import 'spotify_adapter.dart';
import 'youtube_music_adapter.dart';
import 'apple_music_adapter.dart';
import '../auth/token_vault.dart';

class PlatformAdapterFactory {
  static final Map<Platform, PlatformAdapter> _adapters = {};

  static void registerAdapter(Platform platform, PlatformAdapter adapter) {
    _adapters[platform] = adapter;
  }

  static PlatformAdapter? getAdapter(Platform platform) {
    return _adapters[platform];
  }

  static List<PlatformAdapter> getAllAdapters() {
    return _adapters.values.toList();
  }

  static Future<void> initializeAll(TokenVault tokenVault) async {
    // Spotify
    final spotify = SpotifyAdapter(tokenVault);
    if (await spotify.isAuthenticated()) {
      registerAdapter(Platform.spotify, spotify);
    }

    // YouTube Music
    final ytm = YouTubeMusicAdapter(tokenVault);
    if (await ytm.isAuthenticated()) {
      registerAdapter(Platform.youtubeMusic, ytm);
    }

    // Apple Music
    final appleMusic = AppleMusicAdapter(tokenVault);
    // Developer token needs to be set from config
    registerAdapter(Platform.appleMusic, appleMusic);
  }

  static Future<List<UnifiedPlaylist>> fetchAllPlaylists() async {
    final playlists = <UnifiedPlaylist>[];
    for (final adapter in _adapters.values) {
      try {
        final adapterPlaylists = await adapter.fetchPlaylists();
        playlists.addAll(adapterPlaylists);
      } catch (e) {
        // Log error but continue with other platforms
      }
    }
    return playlists;
  }

  static Future<List<UnifiedTrack>> fetchAllSavedTracks() async {
    final tracks = <UnifiedTrack>[];
    for (final adapter in _adapters.values) {
      try {
        final adapterTracks = await adapter.fetchSavedTracks();
        tracks.addAll(adapterTracks);
      } catch (e) {
        // Log error but continue
      }
    }
    return tracks;
  }

  static Future<void> logoutAll() async {
    for (final adapter in _adapters.values) {
      await adapter.logout();
    }
    _adapters.clear();
  }
}