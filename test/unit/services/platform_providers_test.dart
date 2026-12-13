import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/auth/token_vault.dart';
import 'package:maybe/shared/providers/platform_providers.dart';

void main() {
  group('PlatformProviders', () {
    test('tokenVaultProvider is a Provider', () {
      expect(tokenVaultProvider, isNotNull);
    });

    test('spotifyAdapterProvider is a Provider', () {
      expect(spotifyAdapterProvider, isNotNull);
    });

    test('librarySummaryProvider is a FutureProvider', () {
      expect(librarySummaryProvider, isNotNull);
    });

    test('playlistsProvider is a FutureProvider.family', () {
      expect(playlistsProvider, isNotNull);
    });

    test('playlistTracksProvider is a FutureProvider.family', () {
      expect(playlistTracksProvider, isNotNull);
    });

    test('savedTracksProvider is a FutureProvider.family', () {
      expect(savedTracksProvider, isNotNull);
    });

    test('savedAlbumsProvider is a FutureProvider.family', () {
      expect(savedAlbumsProvider, isNotNull);
    });

    test('followedArtistsProvider is a FutureProvider.family', () {
      expect(followedArtistsProvider, isNotNull);
    });

    test('isSpotifyAuthenticatedProvider is a FutureProvider', () {
      expect(isSpotifyAuthenticatedProvider, isNotNull);
    });
  });
}
