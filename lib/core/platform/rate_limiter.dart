class RateLimiter {
  final Map<String, DateTime> _lastRequestTimes = {};
  final Map<String, int> _consecutiveFailures = {};
  final Map<String, DateTime> _cooldownUntil = {};

  static final RateLimiter _instance = RateLimiter._internal();
  factory RateLimiter() => _instance;
  RateLimiter._internal();

  static const _defaultMinDelay = Duration(milliseconds: 200);
  static const _maxBackoffDelay = Duration(seconds: 30);
  static const _consecutiveFailureThreshold = 3;

  Future<void> waitIfNeeded(String endpoint) async {
    final cooldown = _cooldownUntil[endpoint];
    if (cooldown != null && DateTime.now().isBefore(cooldown)) {
      final waitMs = cooldown.difference(DateTime.now()).inMilliseconds;
      await Future.delayed(Duration(milliseconds: waitMs));
    }

    final lastTime = _lastRequestTimes[endpoint];
    if (lastTime != null) {
      final elapsed = DateTime.now().difference(lastTime);
      final minDelay = _calculateBackoff(endpoint);
      if (elapsed < minDelay) {
        await Future.delayed(minDelay - elapsed);
      }
    }
  }

  void recordSuccess(String endpoint) {
    _lastRequestTimes[endpoint] = DateTime.now();
    _consecutiveFailures.remove(endpoint);
    _cooldownUntil.remove(endpoint);
  }

  void recordFailure(String endpoint, {bool isRateLimit = false}) {
    _lastRequestTimes[endpoint] = DateTime.now();
    final failures = (_consecutiveFailures[endpoint] ?? 0) + 1;
    _consecutiveFailures[endpoint] = failures;

    if (isRateLimit || failures >= _consecutiveFailureThreshold) {
      final backoff = _calculateBackoff(endpoint) * 2;
      final clampedBackoff =
          backoff > _maxBackoffDelay ? _maxBackoffDelay : backoff;
      _cooldownUntil[endpoint] = DateTime.now().add(clampedBackoff);
    }
  }

  void clear(String endpoint) {
    _lastRequestTimes.remove(endpoint);
    _consecutiveFailures.remove(endpoint);
    _cooldownUntil.remove(endpoint);
  }

  Duration _calculateBackoff(String endpoint) {
    final failures = _consecutiveFailures[endpoint] ?? 0;
    final baseDelay = _defaultMinDelay;
    final exponentialMs = baseDelay.inMilliseconds * (1 << failures);
    return Duration(milliseconds: exponentialMs);
  }

  bool isCoolingDown(String endpoint) {
    final cooldown = _cooldownUntil[endpoint];
    return cooldown != null && DateTime.now().isBefore(cooldown);
  }
}
