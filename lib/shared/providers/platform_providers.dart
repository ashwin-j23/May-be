import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/auth/token_vault.dart';
import '../../core/platform/spotify_adapter.dart';
import '../../shared/models/unified.dart';

final tokenVaultProvider = Provider<TokenVault>((ref) {
  return TokenVault(const FlutterSecureStorage());
});

final spotifyAdapterProvider = Provider<SpotifyAdapter>((ref) {
  return SpotifyAdapter(ref.watch(tokenVaultProvider));
});

final librarySummaryProvider = FutureProvider<LibrarySummary>((ref) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.fetchLibrarySummary();
});

final playlistsProvider = FutureProvider.family<List<UnifiedPlaylist>, int>((ref, offset) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.fetchPlaylists(offset: offset);
});

final playlistTracksProvider = FutureProvider.family<List<UnifiedTrack>, String>((ref, playlistId) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.fetchPlaylistTracks(playlistId);
});

final savedTracksProvider = FutureProvider.family<List<UnifiedTrack>, int>((ref, offset) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.fetchSavedTracks(offset: offset);
});

final savedAlbumsProvider = FutureProvider.family<List<UnifiedAlbum>, int>((ref, offset) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.fetchSavedAlbums(offset: offset);
});

final followedArtistsProvider = FutureProvider.family<List<UnifiedArtist>, int>((ref, offset) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.fetchFollowedArtists(offset: offset);
});

final recentlyPlayedProvider = FutureProvider<List<UnifiedTrack>>((ref) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.fetchRecentlyPlayed();
});

final recommendationsProvider = FutureProvider<List<UnifiedTrack>>((ref) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.fetchRecommendations();
});

final likedSongsProvider = FutureProvider.family<List<UnifiedTrack>, int>((ref, offset) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.fetchSavedTracks(offset: offset);
});

final isSpotifyAuthenticatedProvider = FutureProvider<bool>((ref) async {
  final spotify = ref.watch(spotifyAdapterProvider);
  return spotify.isAuthenticated();
});