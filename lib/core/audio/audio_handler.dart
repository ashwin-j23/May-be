import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';
import 'package:soundbridge/shared/models/unified.dart';

enum PlayerRepeatMode { off, one, all }

class SoundBridgeAudioHandler extends BaseAudioHandler {
  final AudioPlayer _player = AudioPlayer();
  final ConcatenatingAudioSource _playlist = ConcatenatingAudioSource(children: []);
  final BehaviorSubject<List<UnifiedTrack>> _queueSubject = BehaviorSubject.seeded([]);
  final BehaviorSubject<int> _currentIndexSubject = BehaviorSubject.seeded(-1);
  final BehaviorSubject<UnifiedTrack?> _currentTrackSubject = BehaviorSubject.seeded(null);

  SoundBridgeAudioHandler() {
    _setupPlayer();
  }

  void _setupPlayer() {
    _player.playbackEventStream.map(_transformEvent).pipe(playbackState);

    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _player.seekToNext();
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
      },
      androidCompactActionIndices: const [0, 1, 3],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[_player.processingState] ?? AudioProcessingState.idle,
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    );
  }

  @override
  Future<void> setQueue(List<MediaItem> mediaItems) async {
    final sources = mediaItems.map((item) {
      return AudioSource.uri(
        Uri.parse(item.extras!['stream_url'] as String),
        tag: item,
      );
    }).toList();

    await _playlist.clear();
    await _playlist.addAll(sources);
    await _player.setAudioSource(_playlist);
  }

  @override
  Future<void> play() => _player.play();
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> stop() => _player.stop();
  @override
  Future<void> seek(Duration position) => _player.seek(position);
  @override
  Future<void> skipToNext() => _player.seekToNext();
  @override
  Future<void> skipToPrevious() => _player.seekToPrevious();
  @override
  Future<void> skipToQueueItem(int index) => _player.seek(Duration.zero, index: index);

  Future<void> setQueueFromTracks(List<UnifiedTrack> tracks) async {
    final mediaItems = tracks.map((track) => MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artistNames,
      album: track.album.title,
      artUri: track.album.coverUrl,
      extras: {'stream_url': track.streamUrl ?? ''},
    )).toList();

    _queueSubject.add(tracks);
    await setQueue(mediaItems);
  }

  AudioPlayer get player => _player;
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