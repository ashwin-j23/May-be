import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';
import 'package:flutter/foundation.dart';
import 'package:soundbridge/shared/models/unified.dart';
import '../../shared/utils/logger.dart';
import 'prefetch_buffer.dart';
import 'quality_selector.dart';
import 'gapless_player.dart';

enum PlayerRepeatMode { off, one, all }

class SoundBridgeAudioHandler extends BaseAudioHandler {
  final AudioPlayer _player = AudioPlayer();
  final ConcatenatingAudioSource _playlist =
      ConcatenatingAudioSource(children: []);
  final BehaviorSubject<List<UnifiedTrack>> _queueSubject =
      BehaviorSubject.seeded([]);
  final BehaviorSubject<int> _currentIndexSubject =
      BehaviorSubject.seeded(-1);
  final BehaviorSubject<UnifiedTrack?> _currentTrackSubject =
      BehaviorSubject.seeded(null);
  final QualitySelector _qualitySelector = QualitySelector();
  final GaplessPlayer _gaplessPlayer;
  final PrefetchBuffer _prefetchBuffer;

  StreamSubscription<PlaybackEvent>? _eventSubscription;
  StreamSubscription<PlayerState>? _stateSubscription;

  final Completer<void> _initCompleter = Completer<void>();

  SoundBridgeAudioHandler()
      : _gaplessPlayer = GaplessPlayer(_player),
        _prefetchBuffer = PrefetchBuffer(_player);

  Future<void> initialize() async {
    await _configurePlayer();
    _listenToPlayer();
    AudioLogger.i('SoundBridgeAudioHandler initialized');
  }

  Future<void> _configurePlayer() async {
    try {
      await _player.setAudioSource(_playlist);
      await _gaplessPlayer.attach(_player);
    } catch (e, stackTrace) {
      AudioLogger.e('Player configuration failed',
          error: e, stackTrace: stackTrace);
      rethrow;
    }
  }

  void _listenToPlayer() {
    _eventSubscription =
        _player.playbackEventStream.map(_transformEvent).pipe(playbackState);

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
      if (_currentIndexSubject.value >= 0 &&
          _queueSubject.value.isNotEmpty) {
        _prefetchBuffer.prefetchNextTracks(
          queue: _queueSubject.value,
          currentIndex: _currentIndexSubject.value,
          count: 2,
        );
      }
    });

    _player.currentIndexStream.listen((index) {
      _currentIndexSubject.add(index);
      final queue = _queueSubject.value;
      if (index >= 0 && index < queue.length) {
        _currentTrackSubject.add(queue[index]);
      } else {
        _currentTrackSubject.add(null);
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
      }[processingState] ?? AudioProcessingState.idle,
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: currentIndex >= 0 ? currentIndex : 0,
      repeatMode: _convertRepeatMode(_player.loopMode),
      shuffleMode:
          _player.shuffleModeEnabled ? AudioServiceRepeatMode.all : null,
    );
  }

  AudioServiceRepeatMode _convertRepeatMode(LoopMode mode) {
    switch (mode) {
      case LoopMode.off:
        return AudioServiceRepeatMode.off;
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
      mediaItemSubject.add(mediaItem);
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

    await _playlist.clear();
    await _playlist.addAll(tracks);
    await _player.setAudioSource(_playlist, initialIndex: 0);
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
      AudioLogger.e(
          'Skip to previous failed', error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _playlist.children.length) return;
    try {
      await _player.seek(Duration.zero, index: index);
      AudioLogger.i('Skipped to queue item $index');
    } catch (e, stackTrace) {
      AudioLogger.e('Skip to queue item failed',
          error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    try {
      switch (repeatMode) {
        case AudioServiceRepeatMode.off:
          await _player.setLoopMode(LoopMode.off);
          break;
        case AudioServiceRepeatMode.one:
          await _player.setLoopMode(LoopMode.one);
          break;
        case AudioServiceRepeatMode.all:
          await _player.setLoopMode(LoopMode.all);
          break;
        case AudioServiceRepeatMode.unknown:
          break;
      }
      AudioLogger.i('Repeat mode set to $repeatMode');
    } catch (e, stackTrace) {
      AudioLogger.e('Set repeat mode failed',
          error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    try {
      await _player.setShuffleMode(
        shuffleMode == AudioServiceShuffleMode.all
            ? ShuffleMode.all
            : ShuffleMode.none,
      );
      AudioLogger.i('Shuffle mode set to $shuffleMode');
    } catch (e, stackTrace) {
      AudioLogger.e('Set shuffle mode failed',
          error: e, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> onTaskRemoved() async {
    AudioLogger.i('Task removed');
    await stop();
    await _player.dispose();
    await _eventSubscription?.cancel();
    await _stateSubscription?.cancel();
    await _queueSubject.close();
    await _currentIndexSubject.close();
    await _currentTrackSubject.close();
  }

  @override
  Future<void> onNotificationDeleted() async {
    AudioLogger.i('Notification deleted');
    await stop();
    await _player.dispose();
    await _eventSubscription?.cancel();
    await _stateSubscription?.cancel();
    await _queueSubject.close();
    await _currentIndexSubject.close();
    await _currentTrackSubject.close();
  }

  Future<void> setQueueFromTracks(List<UnifiedTrack> tracks) async {
    final mediaItems = tracks.map((track) {
      return MediaItem(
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
    }).toList();

    _queueSubject.add(tracks);
    await setQueue(mediaItems);
    _queueSubject.add(tracks);
    _currentIndexSubject.add(0);
    AudioLogger.i('Queue set from tracks: ${tracks.length} tracks');
  }

  Future<AppResult<void>> playTrack(UnifiedTrack track) async {
    try {
      final streamConfig = await _qualitySelector
          .selectBestStreamForTrack(track, UserSubscriptionTier.premium);

      final mediaItem = MediaItem(
        id: track.id,
        title: track.title,
        artist: track.artistNames,
        album: track.album.title,
        artUri: Uri.parse(track.album.coverUrl),
        duration: Duration(milliseconds: track.durationMs),
        extras: {
          'stream_url': streamConfig.url,
          'platform': track.platform.name,
          'bitrate': streamConfig.bitrate,
          'format': streamConfig.format,
        },
      );

      await _playlist.clear();
      await _playlist.add(AudioSource.uri(
        Uri.parse(streamConfig.url),
        tag: mediaItem,
      ));
      await _player.setAudioSource(_playlist);
      await _player.play();

      _queueSubject.add([track]);
      _currentIndexSubject.add(0);

      AudioLogger.i('Playing track: ${track.title}');
      return const Success(null);
    } catch (e, stackTrace) {
      AudioLogger.e('Play track failed',
          error: e, stackTrace: stackTrace);
      return Failure(AppError.streamUnavailable);
    }
  }

  Future<AppResult<void>> switchQuality(AudioQuality quality) async {
    try {
      final queue = _queueSubject.value;
      final currentIndex = _currentIndexSubject.value;

      if (queue.isEmpty || currentIndex < 0) {
        return const Failure(AppError.invalidInput);
      }

      final currentTrack = queue[currentIndex];
      final streamConfig =
          await _qualitySelector.selectBestStreamForTrack(
              currentTrack, UserSubscriptionTier.premium,
              preferredQuality: quality);

      final wasPlaying = _player.playing;
      final position = _player.position;

      await _player.setAudioSource(
        AudioSource.uri(
          Uri.parse(streamConfig.url),
          tag: MediaItem(
            id: currentTrack.id,
            title: currentTrack.title,
            artist: currentTrack.artistNames,
            album: currentTrack.album.title,
            artUri: Uri.parse(currentTrack.album.coverUrl),
            duration: Duration(milliseconds: currentTrack.durationMs),
            extras: {
              'stream_url': streamConfig.url,
              'platform': currentTrack.platform.name,
              'bitrate': streamConfig.bitrate,
              'format': streamConfig.format,
            },
          ),
        ),
        initialPosition: position,
        preload: true,
      );

      if (wasPlaying) {
        await _player.play();
      }

      AudioLogger.i(
          'Quality switched to ${quality.name} for track: ${currentTrack.title}');
      return const Success(null);
    } catch (e, stackTrace) {
      AudioLogger.e('Quality switch failed',
          error: e, stackTrace: stackTrace);
      return Failure(AppError.streamUnavailable);
    }
  }

  Future<void> prefetchNextTracks(int count) async {
    await _prefetchBuffer.prefetchNextTracks(
      queue: _queueSubject.value,
      currentIndex: _currentIndexSubject.value,
      count: count,
    );
  }

  AudioPlayer get player => _player;
  GaplessPlayer get gaplessPlayer => _gaplessPlayer;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlaybackEvent> get playbackEventStream => _player.playbackEventStream;
  Stream<List<UnifiedTrack>> get queueStream => _queueSubject.stream;
  Stream<int> get currentIndexStream => _currentIndexSubject.stream;
  Stream<UnifiedTrack?> get currentTrackStream => _currentTrackSubject.stream;

  PlayerRepeatMode get repeatMode {
    final loopMode = _player.loopMode;
    switch (loopMode) {
      case LoopMode.off:
        return PlayerRepeatMode.off;
      case LoopMode.one:
        return PlayerRepeatMode.one;
      case LoopMode.all:
        return PlayerRepeatMode.all;
      default:
        return PlayerRepeatMode.off;
    }
  }

  Future<void> setRepeatMode(PlayerRepeatMode mode) async {
    switch (mode) {
      case PlayerRepeatMode.off:
        await _player.setLoopMode(LoopMode.off);
        break;
      case PlayerRepeatMode.one:
        await _player.setLoopMode(LoopMode.one);
        break;
      case PlayerRepeatMode.all:
        await _player.setLoopMode(LoopMode.all);
        break;
    }
  }

  bool get shuffleEnabled => _player.shuffleModeEnabled;

  Future<void> setShuffleEnabled(bool enabled) async {
    await _player.setShuffleModeEnabled(enabled);
  }
}
