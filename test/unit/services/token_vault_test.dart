import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/auth/token_vault.dart';
import 'package:maybe/shared/models/unified.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  group('TokenVault', () {
    late TokenVault vault;
    late FlutterSecureStorage mockStorage;

    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      mockStorage = const FlutterSecureStorage();
      vault = TokenVault(mockStorage);
    });

    test('saveTokens stores access token', () async {
      final tokens = TokenSet(
        accessToken: 'access-123',
        refreshToken: 'refresh-456',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );

      await vault.saveTokens('spotify', tokens);
      final result = await vault.getTokens('spotify');

      expect(result, isNotNull);
      expect(result!.accessToken, 'access-123');
      expect(result.refreshToken, 'refresh-456');
    });

    test('saveTokens without refreshToken stores only access token', () async {
      final tokens = TokenSet(
        accessToken: 'access-123',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );

      await vault.saveTokens('spotify', tokens);
      final result = await vault.getTokens('spotify');

      expect(result, isNotNull);
      expect(result!.accessToken, 'access-123');
      expect(result.refreshToken, isNull);
    });

    test('getTokens returns null when no tokens stored', () async {
      final result = await vault.getTokens('nonexistent');
      expect(result, isNull);
    });

    test('deleteTokens removes stored tokens', () async {
      final tokens = TokenSet(
        accessToken: 'access-123',
        refreshToken: 'refresh-456',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );

      await vault.saveTokens('spotify', tokens);
      await vault.deleteTokens('spotify');
      final result = await vault.getTokens('spotify');

      expect(result, isNull);
    });

    test('clearAll removes all tokens', () async {
      final tokens = TokenSet(
        accessToken: 'access-123',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );

      await vault.saveTokens('spotify', tokens);
      await vault.saveTokens('youtube_music', tokens);
      await vault.clearAll();

      expect(await vault.getTokens('spotify'), isNull);
      expect(await vault.getTokens('youtube_music'), isNull);
    });
  });
}
