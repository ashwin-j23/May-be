import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/shared/models/unified.dart';

void main() {
  group('TokenSet', () {
    test('constructor sets fields', () {
      final expiresAt = DateTime(2025, 1, 1);
      const tokenSet = TokenSet(
        accessToken: 'access-123',
        refreshToken: 'refresh-456',
        expiresAt: null,
      );

      expect(tokenSet.accessToken, 'access-123');
      expect(tokenSet.refreshToken, 'refresh-456');
    });

    test('isExpired returns true when past expiresAt', () {
      final expired = TokenSet(
        accessToken: 'access',
        expiresAt: DateTime.now().subtract(const Duration(hours: 1)),
      );
      expect(expired.isExpired, isTrue);
    });

    test('isExpired returns false when before expiresAt', () {
      final valid = TokenSet(
        accessToken: 'access',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );
      expect(valid.isExpired, isFalse);
    });

    test('toJson serializes correctly', () {
      final expiresAt = DateTime(2025, 1, 1, 0, 0, 0);
      final tokenSet = TokenSet(
        accessToken: 'access-123',
        refreshToken: 'refresh-456',
        expiresAt: expiresAt,
      );

      final json = tokenSet.toJson();
      expect(json['access_token'], 'access-123');
      expect(json['refresh_token'], 'refresh-456');
      expect(json['expires_at'], expiresAt.toIso8601String());
    });

    test('fromJson deserializes correctly', () {
      final expiresAt = DateTime(2025, 1, 1, 0, 0, 0);
      final json = {
        'access_token': 'access-123',
        'refresh_token': 'refresh-456',
        'expires_at': expiresAt.toIso8601String(),
      };

      final tokenSet = TokenSet.fromJson(json);
      expect(tokenSet.accessToken, 'access-123');
      expect(tokenSet.refreshToken, 'refresh-456');
      expect(tokenSet.expiresAt, expiresAt);
    });

    test('fromJson handles null refreshToken', () {
      final expiresAt = DateTime(2025, 1, 1);
      final json = {
        'access_token': 'access-123',
        'expires_at': expiresAt.toIso8601String(),
      };

      final tokenSet = TokenSet.fromJson(json);
      expect(tokenSet.accessToken, 'access-123');
      expect(tokenSet.refreshToken, isNull);
    });

    test('toJson and fromJson are symmetric', () {
      final original = TokenSet(
        accessToken: 'access-123',
        refreshToken: 'refresh-456',
        expiresAt: DateTime(2025, 6, 15, 10, 30, 0),
      );

      final restored = TokenSet.fromJson(original.toJson());
      expect(restored.accessToken, original.accessToken);
      expect(restored.refreshToken, original.refreshToken);
      expect(restored.expiresAt, original.expiresAt);
    });
  });
}
