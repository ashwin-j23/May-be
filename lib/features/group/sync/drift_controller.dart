import 'dart:math' as math;

enum DriftAction { none, adjustRate, seek }

class DriftDecision {
  final DriftAction action;
  final double rate;
  final int? seekToMs;
  final double errorMs;

  const DriftDecision(this.action, this.rate, this.errorMs, {this.seekToMs});

  @override
  String toString() =>
      'DriftDecision($action, rate: $rate, error: ${errorMs.toStringAsFixed(1)})';
}

/// Keeps one phone on the shared timeline.
///
/// Every tick it compares where the audio engine is with where it should be.
/// Small errors are absorbed by playing a little faster or slower (up to
/// [maxRateDelta], which people do not hear); large ones cause a seek.
///
/// Engine positions are coarse (one mixing buffer), so the error is smoothed
/// before deciding, and smoothing restarts after every seek.
class DriftController {
  /// Below this the phone is considered in sync.
  final double deadbandMs;

  /// Rate correction stops once the error is back under this.
  final double settleMs;

  /// Above this, seeking is better than speeding up.
  final double hardSeekMs;

  /// Largest speed change, as a fraction (0.015 = 1.5 %).
  final double maxRateDelta;

  /// How many ms of error one unit of rate removes per second, roughly: at
  /// error E the rate is changed by E / [rateGainMs].
  final double rateGainMs;

  /// Weight of the newest reading in the smoothed error.
  final double smoothing;

  double? _smoothed;
  bool _correcting = false;

  DriftController({
    this.deadbandMs = 8,
    this.settleMs = 3,
    this.hardSeekMs = 150,
    this.maxRateDelta = 0.015,
    this.rateGainMs = 4000,
    this.smoothing = 0.3,
  });

  double? get smoothedErrorMs => _smoothed;

  /// [actualMs]: engine position now. [expectedMs]: where it should be now.
  DriftDecision decide({required int actualMs, required int expectedMs}) {
    final raw = (actualMs - expectedMs).toDouble();

    if (raw.abs() > hardSeekMs) {
      reset();
      return DriftDecision(DriftAction.seek, 1, raw,
          seekToMs: math.max(0, expectedMs));
    }

    final s =
        _smoothed == null ? raw : _smoothed! + smoothing * (raw - _smoothed!);
    _smoothed = s;

    if (_correcting ? s.abs() <= settleMs : s.abs() <= deadbandMs) {
      _correcting = false;
      return DriftDecision(DriftAction.adjustRate, 1, s);
    }
    _correcting = true;
    // Ahead (positive error): slow down. Behind: speed up.
    final delta = (s / rateGainMs).clamp(-maxRateDelta, maxRateDelta);
    return DriftDecision(DriftAction.adjustRate, 1 - delta, s);
  }

  /// Forget history, for example after a seek or a track change.
  void reset() {
    _smoothed = null;
    _correcting = false;
  }
}
