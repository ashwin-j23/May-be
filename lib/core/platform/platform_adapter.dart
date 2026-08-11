import '../../shared/models/unified.dart';

abstract class PlatformAdapter {
  Platform get platform;

  Future<bool> isAuthenticated();
  Future<void> logout();

  Future<LibrarySummary> fetchLibrarySummary();
  Future<List<UnifiedPlaylist>> fetchPlaylists({int limit = 50, int offset = 0});
  Future<List<UnifiedTrack>> fetchPlaylistTracks(String playlistId);
  Future<List<UnifiedTrack>> fetchSavedTracks({int limit = 50, int offset = 0});
  Future<List<UnifiedAlbum>> fetchSavedAlbums({int limit = 50, int offset = 0});
  Future<List<UnifiedArtist>> fetchFollowedArtists({int limit = 50, int offset = 0});
  Future<List<UnifiedTrack>> fetchRecentlyPlayed({int limit = 20});
  Future<List<UnifiedTrack>> fetchRecommendations({int limit = 20, List<String>? seedTrackIds});

  Future<StreamConfig> getStreamUrl(UnifiedTrack track, AudioQuality preferredQuality);
  Future<AudioFeatures?> getAudioFeatures(String trackId);
}