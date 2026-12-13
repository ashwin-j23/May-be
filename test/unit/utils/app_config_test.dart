import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/shared/constants/app_config.dart';

void main() {
  group('AppConfig', () {
    test('development enables logging and disables analytics', () {
      expect(AppConfig.development.appName, 'SoundBridge Dev');
      expect(AppConfig.development.enableLogging, isTrue);
      expect(AppConfig.development.enableAnalytics, isFalse);
    });

    test('staging uses the staging API', () {
      expect(AppConfig.staging.baseUrl, 'https://api-staging.maybe.app');
      expect(AppConfig.staging.enableAnalytics, isTrue);
    });

    test('production disables logging and uses the live API', () {
      expect(AppConfig.production.baseUrl, 'https://api.maybe.app');
      expect(AppConfig.production.enableLogging, isFalse);
      expect(AppConfig.production.enableAnalytics, isTrue);
    });

    test('current resolves to development in tests', () {
      expect(AppConfig.current, same(AppConfig.development));
    });
  });
}
