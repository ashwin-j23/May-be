import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:audio_service/audio_service.dart';
import 'package:soundbridge/core/audio/audio_handler.dart';
import 'package:soundbridge/core/audio/audio_factory.dart';
import 'package:soundbridge/shared/models/unified.dart';

final audioHandlerProvider = FutureProvider<SoundBridgeAudioHandler>((ref) {
  return AudioFactory.getAudioHandler();
});

final currentTrackProvider = StreamProvider<UnifiedTrack?>((ref) {
  final handlerAsync = ref.watch(audioHandlerProvider);
  return handlerAsync.when(
    data: (handler) => handler.currentTrackStream,
    loading: () => const Stream.empty(),
    error: (_, __) => const Stream.empty(),
  );
});

final playbackStateProvider = StreamProvider<PlaybackState>((ref) {
  final handlerAsync = ref.watch(audioHandlerProvider);
  return handlerAsync.when(
    data: (handler) => handler.playbackState,
    loading: () => const Stream.empty(),
    error: (_, __) => const Stream.empty(),
  );
});

final queueProvider = StreamProvider<List<UnifiedTrack>>((ref) {
  final handlerAsync = ref.watch(audioHandlerProvider);
  return handlerAsync.when(
    data: (handler) => handler.queueStream,
    loading: () => const Stream.empty(),
    error: (_, __) => const Stream.empty(),
  );
});

final queueIndexProvider = StreamProvider<int>((ref) {
  final handlerAsync = ref.watch(audioHandlerProvider);
  return handlerAsync.when(
    data: (handler) => handler.currentIndexStream,
    loading: () => const Stream.empty(),
    error: (_, __) => const Stream.empty(),
  );
});

final isPlayingProvider = Provider<bool>((ref) {
  final state = ref.watch(playbackStateProvider).valueOrNull;
  return state?.playing ?? false;
});

final positionProvider = StreamProvider<Duration>((ref) {
  final handlerAsync = ref.watch(audioHandlerProvider);
  return handlerAsync.when(
    data: (handler) => handler.positionStream,
    loading: () => const Stream.empty(),
    error: (_, __) => const Stream.empty(),
  );
});

final durationProvider = StreamProvider<Duration?>((ref) {
  final handlerAsync = ref.watch(audioHandlerProvider);
  return handlerAsync.when(
    data: (handler) => handler.durationStream,
    loading: () => const Stream.empty(),
    error: (_, __) => const Stream.empty(),
  );
});

final shuffleModeProvider = StateProvider<bool>((ref) => false);

final repeatModeProvider = StateProvider<PlayerRepeatMode>((ref) => PlayerRepeatMode.off);
