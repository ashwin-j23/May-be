import 'package:logger/logger.dart';

class AppLogger {
  static final _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 2,
      lineLength: 120,
      colors: true,
      printEmojis: true,
      dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
    ),
    level: Level.debug,
  );

  static void d(String tag, String message) => _logger.d('[$tag] $message');
  static void i(String tag, String message) => _logger.i('[$tag] $message');
  static void w(String tag, String message, {Object? error}) =>
      _logger.w('[$tag] $message', error: error);
  static void e(String tag, String message,
          {Object? error, StackTrace? stackTrace}) =>
      _logger.e('[$tag] $message', error: error, stackTrace: stackTrace);
  static void v(String tag, String message) => _logger.v('[$tag] $message');
  static void wtf(String tag, String message,
          {Object? error, StackTrace? stackTrace}) =>
      _logger.wtf('[$tag] $message', error: error, stackTrace: stackTrace);
}

// Specialized loggers
class AuthLogger {
  static void d(String message) => AppLogger.d('AUTH', message);
  static void i(String message) => AppLogger.i('AUTH', message);
  static void w(String message, {Object? error}) =>
      AppLogger.w('AUTH', message, error: error);
  static void e(String message, {Object? error, StackTrace? stackTrace}) =>
      AppLogger.e('AUTH', message, error: error, stackTrace: stackTrace);
}

class AudioLogger {
  static void d(String message) => AppLogger.d('AUDIO', message);
  static void i(String message) => AppLogger.i('AUDIO', message);
  static void w(String message, {Object? error}) =>
      AppLogger.w('AUDIO', message, error: error);
  static void e(String message, {Object? error, StackTrace? stackTrace}) =>
      AppLogger.e('AUDIO', message, error: error, stackTrace: stackTrace);
}

class NetworkLogger {
  static void d(String message) => AppLogger.d('NETWORK', message);
  static void i(String message) => AppLogger.i('NETWORK', message);
  static void w(String message, {Object? error}) =>
      AppLogger.w('NETWORK', message, error: error);
  static void e(String message, {Object? error, StackTrace? stackTrace}) =>
      AppLogger.e('NETWORK', message, error: error, stackTrace: stackTrace);
}

class StorageLogger {
  static void d(String message) => AppLogger.d('STORAGE', message);
  static void i(String message) => AppLogger.i('STORAGE', message);
  static void w(String message, {Object? error}) =>
      AppLogger.w('STORAGE', message, error: error);
  static void e(String message, {Object? error, StackTrace? stackTrace}) =>
      AppLogger.e('STORAGE', message, error: error, stackTrace: stackTrace);
}

class UILogger {
  static void d(String message) => AppLogger.d('UI', message);
  static void i(String message) => AppLogger.i('UI', message);
  static void w(String message, {Object? error}) =>
      AppLogger.w('UI', message, error: error);
  static void e(String message, {Object? error, StackTrace? stackTrace}) =>
      AppLogger.e('UI', message, error: error, stackTrace: stackTrace);
}
