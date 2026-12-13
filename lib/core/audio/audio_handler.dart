import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';
import 'package:maybe/shared/models/unified.dart';
import '../../shared/utils/logger.dart';
import 'prefetch_buffer.dart';
import 'quality_selector.dart';
import 'gapless_player.dart';

enum PlayerRepeatMode { off, one, all }

class SoundBridgeAudioHandler extends BaseAudioHandler {
  static SoundBridgeAudioHandler? _instance;

  static SoundBridgeAudioHandler get instance {
    _instance ??= SoundBridgeAudioHandler._();
    return _instance!;
  }

  final AudioPlayer _player = AudioPlayer();
  AudioPlayer get player => _player;
  final BehaviorSubject<List<UnifiedTrack>> _queueSubject =
      BehaviorSubject.seeded([]);
  final BehaviorSubject<int> _currentIndexSubject = BehaviorSubject.seeded(-1);
  final BehaviorSubject<UnifiedTrack?> _currentTrackSubject =
      BehaviorSubject.seeded(null);
  final QualitySelector _qualitySelector = QualitySelector();
  late final GaplessPlayer _gaplessPlayer;
  late final PrefetchBuffer _prefetchBuffer;

  StreamSubscription<void>? _eventSubscription;
  StreamSubscription<void>? _stateSubscription;

  SoundBridgeAudioHandler._() {
    _gaplessPlayer = GaplessPlayer();
    _prefetchBuffer = PrefetchBuffer();
    _init();
  }

  factory SoundBridgeAudioHandler() => instance;

  Future<void> _init() async {
    _configurePlayer();
    _listenToPlayer();
    AudioLogger.i('SoundBridgeAudioHandler initialized');
  }

  Stream<List<UnifiedTrack>> get queueStream => _queueSubject.stream;
  Stream<int> get currentIndexStream => _currentIndexSubject.stream;
  Stream<UnifiedTrack?> get currentTrackStream => _currentTrackSubject.stream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;

  void _configurePlayer() {
    try {
      _gaplessPlayer.attach(_player);
      _prefetchBuffer.attach(_player);
    } catch (e, stackTrace) {
      AudioLogger.e('Player configuration failed',
          error: e, stackTrace: stackTrace);
    }
  }

  void _listenToPlayer() {
    _eventSubscription = _player.playbackEventStream.listen(
      (event) {
        playbackState.add(_transformEvent(event));
      },
      onError: (e, stackTrace) {
        AudioLogger.e('Playback event stream error',
            error: e, stackTrace: stackTrace);
      },
    );

    _stateSubscription = _player.playerStateStream.listen(
      (state) {
        if (state.processingState == ProcessingState.completed) {
          _handleTrackCompletion();
        }
        _notifyPlaybackState();
      },
      onError: (e, stackTrace) {
        AudioLogger.e('Player state stream error',
            error: e, stackTrace: stackTrace);
      },
    );

    _player.positionStream.listen((position) {
      final currentIndex = _currentIndexSubject.value;
      final queue = _queueSubject.value;
      if (currentIndex >= 0 && queue.isNotEmpty) {
        _prefetchBuffer.prefetchNextTracks(
          queue: queue,
          currentIndex: currentIndex,
          count: 2,
        );
      }
    });

    _player.currentIndexStream.listen((index) {
      if (index != null) {
        _currentIndexSubject.add(index);
        final queue = _queueSubject.value;
        if (index >= 0 && index < queue.length) {
          _currentTrackSubject.add(queue[index]);
        } else {
          _currentTrackSubject.add(null);
        }
      }
    });
  }

  PlaybackState _transformEvent(PlaybackEvent event) {
    final currentIndex = event.currentIndex;
    final processingState = _player.processingState;

    return PlaybackState(
      controls: const [
        MediaControl.pause,
        MediaControl.stop,
        MediaControl.skipToNext,
        MediaControl.skipToPrevious,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
        MediaAction.setRepeatMode,
        MediaAction.setShuffleMode,
      },
      androidCompactActionIndices: const [0, 2, 3],
      processingState: const {
            ProcessingState.idle: AudioProcessingState.idle,
            ProcessingState.loading: AudioProcessingState.loading,
            ProcessingState.buffering: AudioProcessingState.buffering,
            ProcessingState.ready: AudioProcessingState.ready,
            ProcessingState.completed: AudioProcessingState.completed,
          }[processingState] ??
          AudioProcessingState.idle,
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: currentIndex ?? 0,
      repeatMode: _convertRepeatMode(_player.loopMode),
      shuffleMode: _player.shuffleModeEnabled
          ? AudioServiceShuffleMode.all
          : AudioServiceShuffleMode.none,
    );
  }

  AudioServiceRepeatMode _convertRepeatMode(LoopMode mode) {
    switch (mode) {
      case LoopMode.off:
        return AudioServiceRepeatMode.none;
      case LoopMode.one:
        return AudioServiceRepeatMode.one;
      case LoopMode.all:
        return AudioServiceRepeatMode.all;
    }
  }

  void _handleTrackCompletion() {
    final queue = _queueSubject.value;
    if (queue.isEmpty) return;

    final nextIndex = _currentIndexSubject.value + 1;
    if (nextIndex < queue.length) {
      skipToQueueItem(nextIndex);
    } else {
      AudioLogger.i('Queue completed');
      stop();
    }
  }

  void _notifyPlaybackState() {
    final queue = _queueSubject.value;
    final index = _currentIndexSubject.value;

    if (index >= 0 && index < queue.length) {
      final track = queue[index];
      final mediaItem = MediaItem(
        id: track.id,
        title: track.title,
        artist: track.artistNames,
        album: track.album.title,
        artUri: Uri.parse(track.album.coverUrl),
        duration: Duration(milliseconds: track.durationMs),
        extras: {
          'stream_url': track.streamUrl ?? '',
          'platform': track.platform.name,
          'bitrate': track.bitrate,
          'format': track.format.name,
        },
      );
      this.mediaItem.add(mediaItem);
    }
  }

  @override
  Future<void> setQueue(List<MediaItem> mediaItems) async {
    final tracks = mediaItems.map((item) {
      return AudioSource.uri(
        Uri.parse(item.extras?['stream_url'] as String? ?? item.id),
        tag: item,
      );
    }).toList();

    await _player.setAudioSource(
      ConcatenatingAudioSource(children: tracks),
      initialIndex: 0,
      preload: true,
    );
    AudioLogger.i('Queue set: ${tracks.length} tracks');
  }

  @override
  Future<void> play() async {
    try {
      await _player.play();
      AudioLogger.i('Playback started');
    } catch (e, stackTrace) {
      AudioLogger.e('Play failed', error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> pause() async {
    try {
      await _player.pause();
      AudioLogger.i('Playback paused');
    } catch (e, stackTrace) {
      AudioLogger.e('Pause failed', error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _player.stop();
      AudioLogger.i('Playback stopped');
    } catch (e, stackTrace) {
      AudioLogger.e('Stop failed', error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);
      AudioLogger.d('Seek to $position');
    } catch (e, stackTrace) {
      AudioLogger.e('Seek failed', error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> skipToNext() async {
    try {
      await _player.seekToNext();
      AudioLogger.i('Skipped to next track');
    } catch (e, stackTrace) {
      AudioLogger.e('Skip to next failed', error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    try {
      await _player.seekToPrevious();
      AudioLogger.i('Skipped to previous track');
    } catch (e, stackTrace) {
      AudioLogger.e('Skip to previous failed',
          error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    try {
      await _player.seek(Duration.zero, index: index);
      AudioLogger.i('Skipped to queue item $index');
    } catch (e, stackTrace) {
      AudioLogger.e('Skip to queue item failed',
          error: e, stackTrace: stackTrace);
    }
  }
}
