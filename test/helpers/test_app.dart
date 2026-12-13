import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/auth/token_vault.dart';
import 'package:maybe/shared/models/unified.dart';
import 'package:maybe/shared/providers/platform_providers.dart';

import 'mock_audio_channels.dart';

/// Provider overrides that replace every network-backed provider with
/// empty, already-resolved data so screens render their real empty states
/// without touching Spotify or platform channels.
List<Override> emptyLibraryOverrides({
  List<UnifiedPlaylist> playlists = const [],
  List<UnifiedTrack> tracks = const [],
}) {
  return [
    tokenVaultProvider
        .overrideWithValue(TokenVault(const FlutterSecureStorage())),
    librarySummaryProvider.overrideWith(
      (ref) async => LibrarySummary(
        platform: Platform.spotify,
        totalPlaylists: playlists.length,
        totalTracks: tracks.length,
        totalArtists: 0,
        totalAlbums: 0,
      ),
    ),
    playlistsProvider.overrideWith((ref, offset) async => playlists),
    savedTracksProvider.overrideWith((ref, offset) async => tracks),
    savedAlbumsProvider.overrideWith((ref, offset) async => const []),
    followedArtistsProvider.overrideWith((ref, offset) async => const []),
    isSpotifyAuthenticatedProvider.overrideWith((ref) async => false),
  ];
}

/// Prepares platform fakes shared by every widget test.
void setUpWidgetTestEnvironment() {
  mockAudioPlatformChannels();
  FlutterSecureStorage.setMockInitialValues({});
}

/// Pumps [child] inside a [ProviderScope] and [MaterialApp] with the empty
/// library overrides plus any [overrides] given.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget child, {
  List<Override> overrides = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...emptyLibraryOverrides(), ...overrides],
      child: MaterialApp(home: child),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}
