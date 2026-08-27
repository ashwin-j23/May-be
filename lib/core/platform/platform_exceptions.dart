class PlatformException implements Exception {
  final String message;
  final PlatformErrorCode code;
  final Object? cause;
  final StackTrace? stackTrace;

  const PlatformException({
    required this.message,
    required this.code,
    this.cause,
    this.stackTrace,
  });

  @override
  String toString() => 'PlatformException(${code.name}): $message';
}

enum PlatformErrorCode {
  notAuthenticated,
  authExpired,
  network,
  rateLimited,
  streamUnavailable,
  notFound,
  serverError,
  invalidInput,
  backendFallback,
  unknown,
}
