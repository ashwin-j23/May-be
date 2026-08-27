import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/core/platform/youtube_music_adapter.dart';
import 'package:soundbridge/shared/models/unified.dart';
import 'package:soundbridge/core/auth/token_vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  group('YouTubeMusicAdapter', () {
    test('can be instantiated', () {
      final vault = TokenVault(const FlutterSecureStorage());
      final adapter = YouTubeMusicAdapter(vault);
      expect(adapter, isA<YouTubeMusicAdapter>());
    });

    test('platform is youtubeMusic', () {
      final vault = TokenVault(const FlutterSecureStorage());
      final adapter = YouTubeMusicAdapter(vault);
      expect(adapter.platform, Platform.youtubeMusic);
    });
  });
}
