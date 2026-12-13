import '../models/group_models.dart';

/// How the engine should render one phone's role.
class RoleMix {
  /// Gain for the left and right outputs (SoLoud `setPanAbsolute`).
  final double panLeft;
  final double panRight;

  /// Overall volume, 0–1.
  final double volume;

  /// Low-pass cutoff in Hz, or null for no filter.
  final double? lowPassHz;

  const RoleMix({
    required this.panLeft,
    required this.panRight,
    required this.volume,
    this.lowPassHz,
  });

  /// Combines the role with the member and zone volume.
  ///
  /// Left and right keep only one channel of the stereo file. On a phone
  /// with one speaker the system then plays just that channel, which is what
  /// gives the stereo spread across two phones.
  factory RoleMix.of(SpeakerRole role,
      {double memberVolume = 1, double zoneVolume = 1}) {
    final v = (memberVolume * zoneVolume).clamp(0.0, 1.0);
    switch (role) {
      case SpeakerRole.stereo:
      case SpeakerRole.center:
        return RoleMix(panLeft: 1, panRight: 1, volume: v);
      case SpeakerRole.left:
        return RoleMix(panLeft: 1, panRight: 0, volume: v);
      case SpeakerRole.right:
        return RoleMix(panLeft: 0, panRight: 1, volume: v);
      case SpeakerRole.bass:
        return RoleMix(panLeft: 1, panRight: 1, volume: v, lowPassHz: 150);
      case SpeakerRole.muted:
        return const RoleMix(panLeft: 1, panRight: 1, volume: 0);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is RoleMix &&
      other.panLeft == panLeft &&
      other.panRight == panRight &&
      other.volume == volume &&
      other.lowPassHz == lowPassHz;

  @override
  int get hashCode => Object.hash(panLeft, panRight, volume, lowPassHz);
}
