import 'package:flutter/foundation.dart';

import '../../shared/models/unified.dart';
import '../../src/rust/api/services.dart' as rs;
import '../auth/token_vault.dart';
import '../native/convert.dart';
import 'platform_adapter.dart';

/// A [PlatformAdapter] whose requests and parsing run in the Rust core
/// (`rust/src/clients`). Tokens stay in the [TokenVault]; each call hands
/// the current access token to Rust.
///
/// Used on native platforms once the core has loaded; the Dart adapters
/// remain for the web build.
class RustPlatformAdapter implements PlatformAdapter {
  RustPlatformAdapter(this.platform, this._vault,
      {@visibleForTesting this.baseUrl})
      : assert(platform != Platform.unknown);

  /// Sends every request here instead of the service; for tests.
  final String? baseUrl;

  @override
  final Platform platform;
  final TokenVault _vault;

  /// Apple Music's developer token (a signed JWT from the backend).
  String? _developerToken;

  Future<void> setDeveloperToken(String token) async {
    _developerToken = token;
  }

  String get _vaultKey => switch (platform) {
        Platform.spotify => 'spotify',
        Platform.youtubeMusic => 'youtube_music',
        _ => 'apple_music',
      };

  static String get _appPlatform {
    if (kIsWeb) return 'Web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.windows => 'Windows',
      TargetPlatform.linux => 'Linux',
      _ => 'Unknown',
    };
  }

  static String get _userAgent => switch (defaultTargetPlatform) {
        TargetPlatform.android =>
          'Mozilla/5.0 (Linux; Android 10; SM-G973F) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
        TargetPlatform.iOS =>
          'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Mobile/15E148 Safari/604.1',
        _ =>
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      };

  /// A client for the current tokens, or null when signed out.
  Future<rs.MusicService?> _service() async {
    final tokens = await _vault.getTokens(_vaultKey);
    if (platform == Platform.appleMusic) {
      if (_developerToken == null) return null;
    } else if (tokens == null) {
      return null;
    }
    return rs.MusicService.withBaseUrl(
      baseUrl: baseUrl,
      platform: RustConvert.platform(platform),
      auth: rs.ServiceAuth(
        accessToken: tokens?.accessToken ?? '',
        developerToken: _developerToken,
        appPlatform: _appPlatform,
        userAgent: _userAgent,
      ),
    );
  }

  Future<rs.MusicService> _required() async {
    final s = await _service();
    if (s == null) {
      throw Exception(platform == Platform.appleMusic
          ? 'Developer token not set'
          : 'Not authenticated');
    }
    return s;
  }

  @override
  Future<bool> isAuthenticated() async {
    final tokens = await _vault.getTokens(_vaultKey);
    final signedIn = tokens != null && !tokens.isExpired;
    return platform == Platform.appleMusic
        ? signedIn && _developerToken != null
        : signedIn;
  }

  @override
  Future<void> logout() => _vault.deleteTokens(_vaultKey);

  @override
  Future<LibrarySummary> fetchLibrarySummary() async =>
      RustConvert.summaryFrom(await (await _required()).librarySummary());

  @override
  Future<List<UnifiedPlaylist>> fetchPlaylists(
      {int limit = 50, int offset = 0}) async {
    final r = await (await _required()).playlists(limit: limit, offset: offset);
    return r.map(RustConvert.playlistFrom).toList();
  }

  @override
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId) async {
    final r = await (await _required()).playlistTracks(playlistId: playlistId);
    return r.map(RustConvert.trackFrom).toList();
  }

  @override
  Future<List<UnifiedTrack>> fetchSavedTracks(
      {int limit = 50, int offset = 0}) async {
    final r =
        await (await _required()).savedTracks(limit: limit, offset: offset);
    return r.map(RustConvert.trackFrom).toList();
  }

  @override
  Future<List<UnifiedAlbum>> fetchSavedAlbums(
      {int limit = 50, int offset = 0}) async {
    final r =
        await (await _required()).savedAlbums(limit: limit, offset: offset);
    return r.map(RustConvert.albumFrom).toList();
  }

  @override
  Future<List<UnifiedArtist>> fetchFollowedArtists(
      {int limit = 50, int offset = 0}) async {
    final r =
        await (await _required()).followedArtists(limit: limit, offset: offset);
    return r.map(RustConvert.artistFrom).toList();
  }

  @override
  Future<StreamConfig> getStreamUrl(
      UnifiedTrack track, AudioQuality preferredQuality) async {
    final r = await (await _required()).streamUrl(sourceId: track.sourceId);
    return RustConvert.streamFrom(r);
  }

  @override
  Future<AudioFeatures?> getAudioFeatures(String trackId) async {
    final s = await _service();
    if (s == null) return null;
    return RustConvert.featuresFrom(await s.audioFeatures(trackId: trackId));
  }

  @override
  Future<List<UnifiedTrack>> search(String query,
      {int limit = 20, int offset = 0}) async {
    final r = await (await _required())
        .search(query: query, limit: limit, offset: offset);
    return r.map(RustConvert.trackFrom).toList();
  }

  @override
  Future<List<String>> searchSuggestions(String query, {int limit = 5}) async {
    final s = await _service();
    if (s == null) return [];
    return s.searchSuggestions(query: query, limit: limit);
  }

  @override
  Future<List<UnifiedTrack>> fetchRecentlyPlayed() async {
    final r = await (await _required()).recentlyPlayed();
    return r.map(RustConvert.trackFrom).toList();
  }

  @override
  Future<List<UnifiedTrack>> fetchRecommendations() async {
    final r = await (await _required()).recommendations();
    return r.map(RustConvert.trackFrom).toList();
  }
}
