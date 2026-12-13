import 'logger.dart';

sealed class AppResult<T> {
  const AppResult();

  T? get data => this is Success<T> ? (this as Success<T>).data : null;
  AppError? get error => this is Failure<T> ? (this as Failure<T>).error : null;
  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is Failure<T>;
}

class Success<T> extends AppResult<T> {
  @override
  final T data;
  const Success(this.data);
}

class Failure<T> extends AppResult<T> {
  @override
  final AppError error;
  const Failure(this.error);
}

enum AppError {
  network,
  authExpired,
  streamUnavailable,
  storageFull,
  unknown,
  permissionDenied,
  notAuthenticated,
  invalidInput,
  serverError,
}

extension AppErrorExtension on AppError {
  String get userMessage {
    switch (this) {
      case AppError.network:
        return 'Network unavailable. Please check your connection.';
      case AppError.authExpired:
        return 'Session expired. Please re-authenticate.';
      case AppError.streamUnavailable:
        return 'This track is unavailable for streaming.';
      case AppError.storageFull:
        return 'Storage full. Please free space or reduce download quality.';
      case AppError.permissionDenied:
        return 'Permission denied. Please grant required permissions.';
      case AppError.notAuthenticated:
        return 'Please connect a music service first.';
      case AppError.invalidInput:
        return 'Invalid input. Please check and try again.';
      case AppError.serverError:
        return 'Server error. Please try again later.';
      case AppError.unknown:
        return 'An unexpected error occurred.';
    }
  }

  String get technicalMessage {
    switch (this) {
      case AppError.network:
        return 'Network request failed';
      case AppError.authExpired:
        return 'Access token expired, refresh failed';
      case AppError.streamUnavailable:
        return 'Stream URL returned 404/403';
      case AppError.storageFull:
        return 'Device storage quota exceeded';
      case AppError.permissionDenied:
        return 'Required permission not granted';
      case AppError.notAuthenticated:
        return 'No valid platform tokens';
      case AppError.invalidInput:
        return 'Validation failed';
      case AppError.serverError:
        return 'Backend returned 5xx';
      case AppError.unknown:
        return 'Unhandled exception';
    }
  }
}

typedef AsyncResult<T> = Future<AppResult<T>>;

extension FutureResultExtension<T> on Future<T> {
  Future<AppResult<T>> toResult() async {
    try {
      final data = await this;
      return Success(data);
    } on AppError catch (e) {
      return Failure(e);
    } catch (e, stackTrace) {
      AppLogger.e('FutureResultExtension', 'Unexpected error',
          error: e, stackTrace: stackTrace);
      return const Failure(AppError.unknown);
    }
  }
}

extension ResultMapping<T> on AppResult<T> {
  AppResult<U> map<U>(U Function(T) transform) {
    return this is Success<T>
        ? Success(transform((this as Success<T>).data))
        : Failure((this as Failure<T>).error);
  }

  Future<AppResult<U>> asyncMap<U>(Future<U> Function(T) transform) async {
    if (this is Failure<T>) return Failure((this as Failure<T>).error);
    try {
      final data = await transform((this as Success<T>).data);
      return Success(data);
    } on AppError catch (e) {
      return Failure(e);
    } catch (e, stackTrace) {
      AppLogger.e('ResultMapping', 'Async map error',
          error: e, stackTrace: stackTrace);
      return const Failure(AppError.unknown);
    }
  }
}
