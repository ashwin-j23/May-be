import 'dart:async';

class CacheEntry<T> {
  final T value;
  final DateTime expiry;

  CacheEntry(this.value, this.expiry);

  bool get isExpired => DateTime.now().isAfter(expiry);
}

class Cache {
  Cache._();

  static final Cache _instance = Cache._();
  static Cache get instance => _instance;

  final Map<String, CacheEntry<dynamic>> _cache = {};
  final Map<String, Timer> _timers = {};

  T? get<T>(String key) {
    final entry = _cache[key];
    if (entry == null) return null;
    if (entry is CacheEntry<T>) {
      if (entry.isExpired) {
        remove(key);
        return null;
      }
      return entry.value;
    }
    return null;
  }

  void set<T>(String key, T value,
      {Duration ttl = const Duration(minutes: 5)}) {
    _cache[key] = CacheEntry<T>(value, DateTime.now().add(ttl));
    _timers[key]?.cancel();
    _timers[key] = Timer(ttl, () => remove(key));
  }

  void remove(String key) {
    _cache.remove(key);
    _timers[key]?.cancel();
    _timers.remove(key);
  }

  void clear() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _cache.clear();
  }

  bool containsKey(String key) {
    final entry = _cache[key];
    return entry != null && !entry.isExpired;
  }

  int get length => _cache.length;

  void evictExpired() {
    final keysToRemove = <String>[];
    for (final entry in _cache.entries) {
      if (entry.value.isExpired) {
        keysToRemove.add(entry.key);
      }
    }
    for (final key in keysToRemove) {
      remove(key);
    }
  }
}
