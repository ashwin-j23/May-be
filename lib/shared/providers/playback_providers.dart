import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/unified.dart';
import '../../core/audio/audio_factory.dart';
import '../../core/audio/audio_handler.dart';

final currentTrackProvider = StateProvider<UnifiedTrack?>((ref) => null);

final isPlayingProvider = StateProvider<bool>((ref) => false);

final playbackPositionProvider =
    StateProvider<Duration>((ref) => Duration.zero);

final playbackDurationProvider =
    StateProvider<Duration>((ref) => Duration.zero);

final playQueueProvider = StateProvider<List<UnifiedTrack>>((ref) => []);

final currentTrackIndexProvider = StateProvider<int>((ref) => -1);

final repeatModeProvider = StateProvider<int>((ref) => 0);

final shuffleEnabledProvider = StateProvider<bool>((ref) => false);

final volumeProvider = StateProvider<double>((ref) => 1.0);

final audioHandlerProvider = FutureProvider<SoundBridgeAudioHandler>((ref) {
  return AudioFactory.getAudioHandler();
});
