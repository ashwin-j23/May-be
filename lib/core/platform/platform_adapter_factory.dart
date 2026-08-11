import '../../shared/models/unified.dart';
import 'platform_adapter.dart';
import 'spotify_adapter.dart';
import 'youtube_music_adapter.dart';
import 'apple_music_adapter.dart';
import '../auth/token_vault.dart';
import '../../shared/utils/logger.dart';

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

  static Future<List<UnifiedTrack>> searchAll(String query, {int limit = 20}) async {
    final results = <UnifiedTrack>[];
    for (final adapter in _adapters.values) {
      try {
        final adapterResults = await adapter.search(query, limit: limit);
        results.addAll(adapterResults);
      } catch (e) {
        AppLogger.w('PlatformAdapterFactory', 'Search failed for ${adapter.platform}: $e');
      }
    }
    return results;
  }

  static Future<List<String>> getAllSuggestions(String query, {int limit = 5}) async {
    final suggestions = <String>[];
    for (final adapter in _adapters.values) {
      try {
        final adapterSuggestions = await adapter.searchSuggestions(query, limit: limit);
        suggestions.addAll(adapterSuggestions);
      } catch (e) {
        AppLogger.w('PlatformAdapterFactory', 'Suggestions failed for ${adapter.platform}: $e');
      }
    }
    return suggestions.toSet().toList()..take(limit);
  }

  static Future<void> logoutAll() async {
    for (final adapter in _adapters.values) {
      await adapter.logout();
    }
    _adapters.clear();
  }
}