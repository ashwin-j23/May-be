import '../../shared/models/unified.dart';

abstract class PlatformAdapter {
  Platform get platform;

  Future<bool> isAuthenticated();
  Future<void> logout();

  Future<LibrarySummary> fetchLibrarySummary();
  Future<List<UnifiedPlaylist>> fetchPlaylists(
      {int limit = 50, int offset = 0});
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId);
  Future<List<UnifiedTrack>> fetchSavedTracks({int limit = 50, int offset = 0});
  Future<List<UnifiedAlbum>> fetchSavedAlbums({int limit = 50, int offset = 0});
  Future<List<UnifiedArtist>> fetchFollowedArtists(
      {int limit = 50, int offset = 0});

  Future<StreamConfig> getStreamUrl(
      UnifiedTrack track, AudioQuality preferredQuality);
  Future<AudioFeatures?> getAudioFeatures(String trackId);

  Future<List<UnifiedTrack>> search(String query,
      {int limit = 20, int offset = 0});
  Future<List<String>> searchSuggestions(String query, {int limit = 5});
  Future<List<UnifiedTrack>> fetchRecentlyPlayed();
  Future<List<UnifiedTrack>> fetchRecommendations();
}
