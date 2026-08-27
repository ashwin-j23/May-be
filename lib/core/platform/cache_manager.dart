import 'dart:collection';

class CacheEntry<T> {
  final T value;
  final DateTime expiresAt;

  CacheEntry(this.value, this.expiresAt);

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

class CacheManager {
  static final CacheManager _instance = CacheManager._internal();
  factory CacheManager() => _instance;
  CacheManager._internal();

  final Map<String, CacheEntry> _cache = LinkedHashMap<String, CacheEntry>();

  T? get<T>(String key) {
    final entry = _cache[key];
    if (entry == null) return null;
    if (entry is! CacheEntry<T>) return null;
    if (entry.isExpired) {
      _cache.remove(key);
      return null;
    }
    return entry.value;
  }

  void set<T>(String key, T value, {Duration ttl = const Duration(minutes: 5)}) {
    _cache[key] = CacheEntry(value, DateTime.now().add(ttl));
  }

  void invalidate(String key) {
    _cache.remove(key);
  }

  void invalidatePattern(String pattern) {
    final keys = _cache.keys.where((k) => k.contains(pattern)).toList();
    for (final key in keys) {
      _cache.remove(key);
    }
  }

  void clear() {
    _cache.clear();
  }

  int get size => _cache.length;
}
