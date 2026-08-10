import 'package:just_audio/just_audio.dart';

class GaplessPlayer {
  static const _crossfadeDuration = Duration(seconds: 2);
  final AudioPlayer _player;

  GaplessPlayer(this._player) {
    _setupGapless();
  }

  void _setupGapless() {
    _player.setAudioSource(
      ConcatenatingAudioSource(
        children: [],
        useLazyPreparation: true,
        shuffleOrder: DefaultShuffleOrder(),
      ),
    );
  }

  Future<void> setQueueWithCrossfade(List<AudioSource> sources) async {
    final concatenated = ConcatenatingAudioSource(
      children: sources,
      useLazyPreparation: true,
      shuffleOrder: DefaultShuffleOrder(),
    );
    await _player.setAudioSource(concatenated);
  }

  // For Web Audio API crossfade, this would be handled differently
  // This is the Flutter/native implementation approach
}