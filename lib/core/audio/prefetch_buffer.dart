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
  AudioPlayer? _player;
  final Dio _dio;
  final Duration _cacheMaxAge = const Duration(minutes: 5);

  StreamSubscription<PlaybackEvent>? _prefetchSubscription;

  PrefetchBuffer([Dio? dio])
      : _dio = dio ?? Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 10),
        )) {
    // Player will be attached later
  }

  void attach(AudioPlayer player) {
    _player = player;
    _setupPrefetch();
  }

  void _setupPrefetch() {
    if (_player == null) return;
    _prefetchSubscription = _player!.playbackEventStream.listen(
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
    if (_player == null) return;
    final currentIndex = event.currentIndex;
    final queue = _player!.audioSource;
    final children = switch (queue) {
      ConcatenatingAudioSource() => queue.children,
      _ => <AudioSource>[],
    };

    if (children.isEmpty || currentIndex == null || currentIndex < 0) return;

    final duration = event.duration;
    final position = event.updatePosition;

    if (duration == null || position == null) return;

    final progress = position.inMilliseconds / duration.inMilliseconds;

    if (progress >= _prefetchThreshold) {
      _prefetchNextTracks(children, currentIndex);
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

      final bytesReceived = <int>[];

      await response.data.stream.forEach((chunk) {
        bytesReceived.addAll(chunk);
      });

      if (bytesReceived.isNotEmpty) {
        final buffer =
            Uint8List.fromList(bytesReceived.take(_bufferSizeBytes).toList());
        _bufferCache[url] = buffer;
        _cacheTimestamps[url] = DateTime.now();

        AudioLogger.d(
            'Prefetched ${buffer.length} bytes for $url');
      }
    } on DioException catch (e) {
      AudioLogger.w('Prefetch failed for $url', error: e);
    } catch (e) {
      AudioLogger.e('Prefetch error for $url',
          error: e);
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
    } on DioException catch (e) {
      AudioLogger.w('Preload failed for $nextTrackUrl',
          error: e);
    } catch (e) {
      AudioLogger.e('Preload error for $nextTrackUrl',
          error: e);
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
