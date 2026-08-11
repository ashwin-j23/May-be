import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/shared/models/unified.dart';

void main() {
  group('AppResult', () {
    test('Success.data returns data', () {
      const success = Success<String>('hello');
      expect(success.data, 'hello');
      expect(success.isSuccess, isTrue);
      expect(success.isFailure, isFalse);
      expect(success.error, isNull);
    });

    test('Failure.error returns error', () {
      const failure = Failure<String>(AppError.network);
      expect(failure.data, isNull);
      expect(failure.isSuccess, isFalse);
      expect(failure.isFailure, isTrue);
      expect(failure.error, AppError.network);
    });
  });

  group('AppErrorExtension', () {
    test('userMessage returns expected strings', () {
      expect(AppError.network.userMessage,
          'Network unavailable. Please check your connection.');
      expect(AppError.authExpired.userMessage,
          'Session expired. Please re-authenticate.');
      expect(AppError.streamUnavailable.userMessage,
          'This track is unavailable for streaming.');
      expect(AppError.storageFull.userMessage,
          'Storage full. Please free space or reduce download quality.');
      expect(AppError.permissionDenied.userMessage,
          'Permission denied. Please grant required permissions.');
      expect(AppError.notAuthenticated.userMessage,
          'Please connect a music service first.');
      expect(AppError.invalidInput.userMessage,
          'Invalid input. Please check and try again.');
      expect(AppError.serverError.userMessage,
          'Server error. Please try again later.');
      expect(AppError.unknown.userMessage,
          'An unexpected error occurred.');
    });

    test('technicalMessage returns expected strings', () {
      expect(AppError.network.technicalMessage, 'Network request failed');
      expect(AppError.authExpired.technicalMessage,
          'Access token expired, refresh failed');
      expect(AppError.streamUnavailable.technicalMessage,
          'Stream URL returned 404/403');
      expect(AppError.storageFull.technicalMessage,
          'Device storage quota exceeded');
      expect(AppError.permissionDenied.technicalMessage,
          'Required permission not granted');
      expect(AppError.notAuthenticated.technicalMessage,
          'No valid platform tokens');
      expect(AppError.invalidInput.technicalMessage, 'Validation failed');
      expect(AppError.serverError.technicalMessage, 'Backend returned 5xx');
      expect(AppError.unknown.technicalMessage, 'Unhandled exception');
    });
  });
}
