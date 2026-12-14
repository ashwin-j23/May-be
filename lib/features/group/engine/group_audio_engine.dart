import '../models/group_models.dart';
import '../sync/role_mix.dart';

/// The audio side of Group Speaker. It plays one fully loaded track and lets
/// the sync loop steer it sample-accurately. Kept behind an interface so the
/// controller can be tested without audio hardware.
abstract class GroupAudioEngine {
  Future<void> init();

  /// Downloads and opens [track]. Calling it again with the loaded track is a
  /// no-op. Throws if the file cannot be fetched or decoded.
  Future<void> load(GroupTrack track);

  String? get loadedTrackId;

  /// Starts (or resumes) audio now, from [positionMs].
  void start(int positionMs);

  void pause();

  void seek(int positionMs);

  bool get isPlaying;

  /// Current engine position in ms.
  int get positionMs;

  /// Playback speed, 1.0 = normal. Used for drift correction.
  void setRate(double rate);

  void applyMix(RoleMix mix);

  /// Stops and frees the loaded track.
  Future<void> unload();

  Future<void> dispose();
}
