import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/core/platform/spotify_adapter.dart';
import 'package:soundbridge/shared/models/unified.dart';
import 'package:soundbridge/core/auth/token_vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  group('SpotifyAdapter', () {
    test('can be instantiated', () {
      final vault = TokenVault(const FlutterSecureStorage());
      final adapter = SpotifyAdapter(vault);
      expect(adapter, isA<SpotifyAdapter>());
    });

    test('platform is spotify', () {
      final vault = TokenVault(const FlutterSecureStorage());
      final adapter = SpotifyAdapter(vault);
      expect(adapter.platform, Platform.spotify);
    });
  });
}
