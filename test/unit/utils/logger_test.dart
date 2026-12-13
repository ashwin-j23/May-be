import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/shared/utils/logger.dart';

void main() {
  group('AppLogger', () {
    test('d logs debug message', () {
      expect(() => AppLogger.d('TAG', 'message'), returnsNormally);
    });

    test('i logs info message', () {
      expect(() => AppLogger.i('TAG', 'message'), returnsNormally);
    });

    test('w logs warning with optional error', () {
      expect(
          () => AppLogger.w('TAG', 'message', error: 'err'), returnsNormally);
    });

    test('e logs error with optional stack trace', () {
      expect(() => AppLogger.e('TAG', 'message', stackTrace: StackTrace.empty),
          returnsNormally);
    });

    test('v logs verbose message', () {
      expect(() => AppLogger.v('TAG', 'message'), returnsNormally);
    });

    test('wtf logs wtf message', () {
      expect(() => AppLogger.wtf('TAG', 'message'), returnsNormally);
    });
  });

  group('Specialized loggers', () {
    test('AuthLogger delegates to AppLogger', () {
      expect(() => AuthLogger.d('msg'), returnsNormally);
      expect(() => AuthLogger.i('msg'), returnsNormally);
      expect(() => AuthLogger.w('msg'), returnsNormally);
      expect(() => AuthLogger.e('msg'), returnsNormally);
    });

    test('AudioLogger delegates to AppLogger', () {
      expect(() => AudioLogger.d('msg'), returnsNormally);
      expect(() => AudioLogger.i('msg'), returnsNormally);
      expect(() => AudioLogger.w('msg'), returnsNormally);
      expect(() => AudioLogger.e('msg'), returnsNormally);
    });

    test('NetworkLogger delegates to AppLogger', () {
      expect(() => NetworkLogger.d('msg'), returnsNormally);
      expect(() => NetworkLogger.i('msg'), returnsNormally);
      expect(() => NetworkLogger.w('msg'), returnsNormally);
      expect(() => NetworkLogger.e('msg'), returnsNormally);
    });

    test('StorageLogger delegates to AppLogger', () {
      expect(() => StorageLogger.d('msg'), returnsNormally);
      expect(() => StorageLogger.i('msg'), returnsNormally);
      expect(() => StorageLogger.w('msg'), returnsNormally);
      expect(() => StorageLogger.e('msg'), returnsNormally);
    });

    test('UILogger delegates to AppLogger', () {
      expect(() => UILogger.d('msg'), returnsNormally);
      expect(() => UILogger.i('msg'), returnsNormally);
      expect(() => UILogger.w('msg'), returnsNormally);
      expect(() => UILogger.e('msg'), returnsNormally);
    });
  });
}
