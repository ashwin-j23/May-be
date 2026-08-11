import 'dart:typed_data';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/foundation.dart';
import '../../shared/models/unified.dart';
import '../../shared/utils/logger.dart';

class PrefetchBuffer {
  static const _bufferSizeBytes = 2 * 1024 * 1024;
  static const _prefetchThreshold = 0.5;
  static const _maxPrefetchCount = 2;

  final Map<String, Uint8List> _bufferCache = {};
  final Map<String, DateTime> _cacheTimestamps = {};
  final AudioPlayer _player;
  final Dio _dio;
  final Duration _cacheMaxAge = const Duration(minutes: 5);

  StreamSubscription<PlaybackEvent>? _prefetchSubscription;

  PrefetchBuffer(this._player, [Dio? dio])
      : _dio = dio ?? Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 10),
        )) {
    _setupPrefetch();
  }

  void _setupPrefetch() {
    _prefetchSubscription = _player.playbackEventStream.listen(
      (event) {
        _maybePrefetchNext(event);
      },
      onError: (e, stackTrace) {
        AudioLogger.e('Prefetch stream error',
            error: e, stackTrace: stackTrace);
      },
    );
  }

  void _maybePrefetchNext(PlaybackEvent event) {
    final currentIndex = event.currentIndex;
    final queue = _player.audioSource
            is ConcatenatingAudioSource
        ? (_player.audioSource as ConcatenatingAudioSource).children
        : null;

    if (queue == null || currentIndex < 0) return;

    final duration = event.duration;
    final position = event.currentPosition;

    if (duration == null || position == null) return;

    final progress = position.inMilliseconds / duration.inMilliseconds;

    if (progress >= _prefetchThreshold) {
      _prefetchNextTracks(queue, currentIndex);
    }
  }

  Future<void> _prefetchNextTracks(
      List<AudioSource> queue, int currentIndex) async {
    final tracksToPrefetch = queue
        .sublist(currentIndex + 1,
            (currentIndex + 1 + _maxPrefetchCount).clamp(0, queue.length))
        .toList();

    for (final source in tracksToPrefetch) {
      final uri = source is UriAudioSource ? source.uri : null;
      if (uri == null) continue;

      final url = uri.toString();
      if (_bufferCache.containsKey(url)) {
        final cachedAt = _cacheTimestamps[url];
        if (cachedAt != null &&
            DateTime.now().difference(cachedAt) < _cacheMaxAge) {
          continue;
        } else {
          _bufferCache.remove(url);
          _cacheTimestamps.remove(url);
        }
      }

      await _prefetchTrack(url);
    }
  }

  Future<void> _prefetchTrack(String url) async {
    if (_bufferCache.containsKey(url)) return;

    try {
      AudioLogger.d('Prefetching track: $url');

      final response = await _dio.get(
        url,
        options: Options(responseType: ResponseType.stream),
      );

      final data = Uint8List(_bufferSizeBytes);
      final bytesReceived = <int>[];
      int totalBytes = 0;

      await response.data.stream.forEach((chunk) {
        bytesReceived.addAll(chunk);
        totalBytes += chunk.length;
      });

      if (bytesReceived.isNotEmpty) {
        final buffer =
            Uint8List.fromList(bytesReceived.take(_bufferSizeBytes).toList());
        _bufferCache[url] = buffer;
        _cacheTimestamps[url] = DateTime.now();

        AudioLogger.d(
            'Prefetched ${buffer.length} bytes for $url');
      }
    } on DioException catch (e, stackTrace) {
      AudioLogger.w('Prefetch failed for $url',
          error: e, stackTrace: stackTrace);
    } catch (e, stackTrace) {
      AudioLogger.e('Prefetch error for $url',
          error: e, stackTrace: stackTrace);
    }
  }

  Future<void> preloadNextTrack(String nextTrackUrl) async {
    if (_bufferCache.containsKey(nextTrackUrl)) return;

    try {
      final response = await _dio.get(
        nextTrackUrl,
        options: Options(responseType: ResponseType.bytes),
      );

      final bytes = Uint8List.fromList(response.data);
      _bufferCache[nextTrackUrl] = bytes;
      _cacheTimestamps[nextTrackUrl] = DateTime.now();

      AudioLogger.d(
          'Preloaded ${bytes.length} bytes for $nextTrackUrl');
    } on DioException catch (e, stackTrace) {
      AudioLogger.w('Preload failed for $nextTrackUrl',
          error: e, stackTrace: stackTrace);
    } catch (e, stackTrace) {
      AudioLogger.e('Preload error for $nextTrackUrl',
          error: e, stackTrace: stackTrace);
    }
  }

  Future<void> prefetchNextTracks({
    required List<UnifiedTrack> queue,
    required int currentIndex,
    int count = 2,
  }) async {
    if (currentIndex < 0 || queue.isEmpty) return;

    final tracksToPrefetch = queue
        .sublist(currentIndex + 1,
            (currentIndex + 1 + count).clamp(0, queue.length))
        .toList();

    for (final track in tracksToPrefetch) {
      if (track.streamUrl != null) {
        await preloadNextTrack(track.streamUrl!);
      }
    }
  }

  Uint8List? getBuffer(String url) => _bufferCache[url];

  void clearCache() {
    _bufferCache.clear();
    _cacheTimestamps.clear();
    AudioLogger.i('Prefetch buffer cache cleared');
  }

  void clearExpiredCache() {
    final now = DateTime.now();
    final expiredKeys = _cacheTimestamps.entries
        .where((entry) => now.difference(entry.value) > _cacheMaxAge)
        .map((entry) => entry.key)
        .toList();

    for (final key in expiredKeys) {
      _bufferCache.remove(key);
      _cacheTimestamps.remove(key);
    }

    if (expiredKeys.isNotEmpty) {
      AudioLogger.d('Cleared ${expiredKeys.length} expired cache entries');
    }
  }

  int get cacheSize => _bufferCache.length;

  void dispose() {
    _prefetchSubscription?.cancel();
    clearCache();
  }
}
