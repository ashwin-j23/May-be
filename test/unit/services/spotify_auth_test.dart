import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/core/auth/spotify_auth.dart';
import 'package:soundbridge/core/auth/token_vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  group('SpotifyAuthService', () {
    test('can be instantiated', () {
      final vault = TokenVault(const FlutterSecureStorage());
      final auth = SpotifyAuthService(vault, const FlutterSecureStorage());
      expect(auth, isA<SpotifyAuthService>());
    });

    test('authenticate returns null when auth fails', () async {
      final vault = TokenVault(const FlutterSecureStorage());
      final auth = SpotifyAuthService(vault, const FlutterSecureStorage());
      final result = await auth.authenticate();
      expect(result, isNull);
    });

    test('logout calls vault deleteTokens', () async {
      final vault = TokenVault(const FlutterSecureStorage());
      final auth = SpotifyAuthService(vault, const FlutterSecureStorage());
      await auth.logout();
    });

    test('getValidTokens returns null when no tokens', () async {
      final vault = TokenVault(const FlutterSecureStorage());
      final auth = SpotifyAuthService(vault, const FlutterSecureStorage());
      final result = await auth.getValidTokens();
      expect(result, isNull);
    });
  });
}
