import '../../shared/models/unified.dart';
import '../../src/rust/api/theme.dart' as rs;
import '../native/convert.dart';
import '../native/maybe_core.dart';

class MoodDetector {
  /// Runs in the Rust core when it is loaded (`rust/src/core/mood.rs`);
  /// the Dart rules below are the same and serve the web build.
  static MoodTag detect(UnifiedTrack track) {
    final features = track.audioFeatures;
    if (MaybeCore.isReady) {
      return RustConvert.moodFrom(
          rs.detectMood(features: RustConvert.features(features)));
    }

    if (features == null) return MoodTag.chill;

    // High energy + positive valence = energetic/happy
    if (features.energy > 0.8 && features.valence > 0.6) {
      return features.tempo > 120 ? MoodTag.energetic : MoodTag.happy;
    }

    // Low energy + low valence = sad/calm
    if (features.energy < 0.3 && features.valence < 0.4) {
      return features.tempo < 100 ? MoodTag.sad : MoodTag.calm;
    }

    // Low valence + low tempo = sad
    if (features.valence < 0.3 && features.tempo < 100) {
      return MoodTag.sad;
    }

    // High valence + high tempo = happy/energetic
    if (features.valence > 0.7 && features.tempo > 120) {
      return MoodTag.happy;
    }

    // Low acousticness + high energy = dark
    if (features.acousticness < 0.3 && features.energy > 0.7) {
      return MoodTag.dark;
    }

    // High acousticness + low energy = calm
    if (features.acousticness > 0.7 && features.energy < 0.4) {
      return MoodTag.calm;
    }

    return MoodTag.chill;
  }

  static List<MoodTag> detectAll(UnifiedTrack track) {
    final features = track.audioFeatures;
    if (MaybeCore.isReady) {
      return rs
          .detectAllMoods(features: RustConvert.features(features))
          .map(RustConvert.moodFrom)
          .toList();
    }
    if (features == null) return [MoodTag.chill];

    final moods = <MoodTag>[];

    if (features.energy > 0.7) moods.add(MoodTag.energetic);
    if (features.valence > 0.6) moods.add(MoodTag.happy);
    if (features.valence < 0.4) moods.add(MoodTag.sad);
    if (features.energy < 0.3 && features.acousticness > 0.5)
      moods.add(MoodTag.calm);
    if (features.acousticness < 0.3 && features.energy > 0.6)
      moods.add(MoodTag.dark);
    if (features.tempo < 80 && features.valence > 0.5)
      moods.add(MoodTag.romantic);

    return moods.isEmpty ? [MoodTag.chill] : moods;
  }
}
