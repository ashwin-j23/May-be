import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/shared/constants/app_config.dart';

void main() {
  group('AppConfig', () {
    test('appName is defined', () {
      expect(appName, isA<String>());
      expect(appName.isNotEmpty, isTrue);
    });

    test('appVersion is defined', () {
      expect(appVersion, isA<String>());
      expect(appVersion.isNotEmpty, isTrue);
    });

    test('defaultQuality is defined', () {
      expect(defaultQuality, isA<String>());
    });

    test('maxConcurrentDownloads is defined', () {
      expect(maxConcurrentDownloads, isA<int>());
      expect(maxConcurrentDownloads, greaterThan(0));
    });

    test('maxStorageBytes is defined', () {
      expect(maxStorageBytes, isA<int>());
      expect(maxStorageBytes, greaterThan(0));
    });
  });
}
