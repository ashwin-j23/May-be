import '../../shared/models/unified.dart';
import 'platform_adapter.dart';
import 'spotify_adapter.dart';
import 'youtube_music_adapter.dart';
import 'apple_music_adapter.dart';
import 'backend_fallback_adapter.dart';
import 'rust_platform_adapter.dart';
import '../native/maybe_core.dart';
import '../auth/token_vault.dart';
import '../../shared/utils/logger.dart';

class PlatformAdapterFactory {
  static final Map<Platform, PlatformAdapter> _adapters = {};
  static final Map<String, DateTime> _lastRefreshTimestamps = {};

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
    // Native builds talk to the services through the Rust core; the web
    // build (no native library) keeps the Dart adapters.
    final rust = MaybeCore.isReady;

    final spotify = rust
        ? RustPlatformAdapter(Platform.spotify, tokenVault)
        : SpotifyAdapter(tokenVault);
    if (await spotify.isAuthenticated()) {
      registerAdapter(Platform.spotify, spotify);
    }

    final ytm = rust
        ? RustPlatformAdapter(Platform.youtubeMusic, tokenVault)
        : YouTubeMusicAdapter(tokenVault);
    if (await ytm.isAuthenticated()) {
      registerAdapter(Platform.youtubeMusic, ytm);
    }

    final appleMusic = rust
        ? RustPlatformAdapter(Platform.appleMusic, tokenVault)
        : AppleMusicAdapter(tokenVault);
    registerAdapter(Platform.appleMusic, appleMusic);

    final backend = BackendFallbackAdapter();
    registerAdapter(Platform.unknown, backend);
  }

  static Future<List<UnifiedPlaylist>> fetchAllPlaylists() async {
    final playlists = <UnifiedPlaylist>[];
    for (final adapter in _adapters.values) {
      final adapterPlaylists = await adapter.fetchPlaylists();
      playlists.addAll(adapterPlaylists);
    }
    return playlists;
  }

  static Future<List<UnifiedTrack>> fetchAllSavedTracks() async {
    final tracks = <UnifiedTrack>[];
    for (final adapter in _adapters.values) {
      final adapterTracks = await adapter.fetchSavedTracks();
      tracks.addAll(adapterTracks);
    }
    return tracks;
  }

  static Future<List<UnifiedTrack>> searchAll(String query,
      {int limit = 20}) async {
    final results = <UnifiedTrack>[];
    for (final adapter in _adapters.values) {
      try {
        final adapterResults = await adapter.search(query, limit: limit);
        results.addAll(adapterResults);
      } catch (e) {
        AppLogger.w('PlatformAdapterFactory',
            'Search failed for ${adapter.platform}: $e');
      }
    }
    return results;
  }

  static Future<List<String>> getAllSuggestions(String query,
      {int limit = 5}) async {
    final suggestions = <String>[];
    for (final adapter in _adapters.values) {
      try {
        final adapterSuggestions =
            await adapter.searchSuggestions(query, limit: limit);
        suggestions.addAll(adapterSuggestions);
      } catch (e) {
        AppLogger.w('PlatformAdapterFactory',
            'Suggestions failed for ${adapter.platform}: $e');
      }
    }
    return suggestions.toSet().toList()..take(limit);
  }

  static Future<void> logoutAll() async {
    for (final adapter in _adapters.values) {
      await adapter.logout();
    }
    _adapters.clear();
    _lastRefreshTimestamps.clear();
  }

  static Future<UnifiedTrack?> searchTrackAcrossAll(String query) async {
    for (final adapter in _adapters.values) {
      final results = await adapter.search(query, limit: 1);
      if (results.isNotEmpty) return results.first;
    }
    return null;
  }

  static void recordRefreshTimestamp(String key) {
    _lastRefreshTimestamps[key] = DateTime.now();
  }

  static DateTime? getLastRefreshTimestamp(String key) {
    return _lastRefreshTimestamps[key];
  }

  static Future<void> clearCache() async {
    _lastRefreshTimestamps.clear();
  }
}
