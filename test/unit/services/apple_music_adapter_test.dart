import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/platform/apple_music_adapter.dart';
import 'package:maybe/shared/models/unified.dart';
import 'package:maybe/core/auth/token_vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  group('AppleMusicAdapter', () {
    test('can be instantiated', () {
      final vault = TokenVault(const FlutterSecureStorage());
      final adapter = AppleMusicAdapter(vault);
      expect(adapter, isA<AppleMusicAdapter>());
    });

    test('platform is appleMusic', () {
      final vault = TokenVault(const FlutterSecureStorage());
      final adapter = AppleMusicAdapter(vault);
      expect(adapter.platform, Platform.appleMusic);
    });
  });
}
