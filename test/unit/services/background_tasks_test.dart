import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/storage/background_tasks.dart';

void main() {
  group('BackgroundTaskManager', () {
    test('initialize is defined', () {
      expect(BackgroundTaskManager.initialize, isA<Function>());
    });

    test('initializeBackgroundService is defined', () {
      expect(
          BackgroundTaskManager.initializeBackgroundService, isA<Function>());
    });

    test('callbackDispatcher is defined', () {
      expect(callbackDispatcher, isNotNull);
    });

    test('onIosBackground is defined', () {
      expect(onIosBackground, isNotNull);
    });

    test('onStart is defined', () {
      expect(onStart, isNotNull);
    });
  });
}
