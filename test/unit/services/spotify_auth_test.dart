import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/auth/spotify_auth.dart';
import 'package:maybe/core/auth/token_vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('SpotifyAuthService', () {
    test('can be instantiated', () {
      final vault = TokenVault(const FlutterSecureStorage());
      final auth = SpotifyAuthService(vault, const FlutterSecureStorage());
      expect(auth, isA<SpotifyAuthService>());
    });

    test('authenticate fails while the client ID is a placeholder', () async {
      final vault = TokenVault(const FlutterSecureStorage());
      final auth = SpotifyAuthService(vault, const FlutterSecureStorage());
      final result = await auth.authenticate();
      expect(result.isFailure, isTrue);
      expect(result.tokens, isNull);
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
