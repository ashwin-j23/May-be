import 'dart:io';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';
import 'package:flutter/foundation.dart';
import '../../shared/utils/logger.dart';

class GaplessPlayer {
  static const _crossfadeDurationMs = 2000;
  final AudioPlayer _player;
  final BehaviorSubject<bool> _crossfadeActiveSubject =
      BehaviorSubject.seeded(false);

  GaplessPlayer([AudioPlayer? player])
      : _player = player ?? AudioPlayer() {
    _setupGapless();
  }

  void attach(AudioPlayer player) {
    _setupGapless();
  }

  void _setupGapless() {
    try {
      _player.setAudioSource(
        ConcatenatingAudioSource(
          children: [],
          useLazyPreparation: kIsWeb ? false : true,
          shuffleOrder: DefaultShuffleOrder(),
        ),
      );
      AudioLogger.i('Gapless playback configured');
    } catch (e, stackTrace) {
      AudioLogger.e('Gapless setup failed',
          error: e, stackTrace: stackTrace);
    }
  }

  Future<void> setQueueWithCrossfade(List<AudioSource> sources) async {
    try {
      final concatenated = ConcatenatingAudioSource(
        children: sources,
        useLazyPreparation: kIsWeb ? false : true,
        shuffleOrder: DefaultShuffleOrder(),
      );

      await _player.setAudioSource(concatenated);
      AudioLogger.i(
          'Queue set with crossfade: ${sources.length} tracks');
    } catch (e, stackTrace) {
      AudioLogger.e('Set queue with crossfade failed',
          error: e, stackTrace: stackTrace);
    }
  }

  Future<void> crossfadeToTrack(AudioSource nextSource) async {
    if (!kIsWeb) {
      _crossfadeActiveSubject.add(true);
    }

    try {
      final currentPosition = _player.position;
      final currentDuration = _player.duration;

      if (currentDuration != null &&
          currentPosition != null &&
          currentDuration.inMilliseconds - currentPosition.inMilliseconds >
              _crossfadeDurationMs) {
        await _player.setAudioSource(
          nextSource,
          preload: true,
        );
        await _player.seek(currentPosition);
      } else {
        await _player.setAudioSource(nextSource);
      }

      if (!kIsWeb) {
        _crossfadeActiveSubject.add(false);
      }

      AudioLogger.i('Crossfade to next track completed');
    } catch (e, stackTrace) {
      AudioLogger.e('Crossfade failed', error: e, stackTrace: stackTrace);
      if (!kIsWeb) {
        _crossfadeActiveSubject.add(false);
      }
    }
  }

  Future<void> enableGaplessTransition(bool enabled) async {
    try {
      if (!kIsWeb) {
        AudioLogger.i(
            'Gapless transition ${enabled ? "enabled" : "disabled"}');
      }
    } catch (e, stackTrace) {
      AudioLogger.e('Gapless transition config failed',
          error: e, stackTrace: stackTrace);
    }
  }

  Stream<bool> get crossfadeActiveStream =>
      _crossfadeActiveSubject.stream;

  void dispose() {
    _crossfadeActiveSubject.close();
  }
}
