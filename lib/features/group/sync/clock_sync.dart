/// Estimates the offset between this phone's clock and the server's, the way
/// NTP does, from ping round trips.
///
/// For each ping sent at local `t0`, answered with server time `ts` and
/// received at local `t3`:
///
///     rtt    = t3 - t0
///     offset = ts - (t0 + t3) / 2      (server = local + offset)
///
/// Wi-Fi delays are uneven, so it keeps the last [window] samples and uses the
/// median offset of the quarter with the lowest round trip.
class ClockSync {
  final int window;
  final List<_Sample> _samples = [];

  ClockSync({this.window = 16});

  void addSample({required int t0, required int serverMs, required int t3}) {
    final rtt = t3 - t0;
    if (rtt < 0 || rtt > 5000) return; // Clock jumped or a lost ping.
    _samples.add(_Sample(serverMs - (t0 + t3) / 2, rtt));
    if (_samples.length > window) _samples.removeAt(0);
  }

  int get sampleCount => _samples.length;

  /// Enough samples to schedule playback.
  bool get isReady => _samples.length >= 3;

  /// Server time minus local time, in ms.
  double get offsetMs {
    if (_samples.isEmpty) return 0;
    final best = [..._samples]..sort((a, b) => a.rtt.compareTo(b.rtt));
    final keep = best
        .take((best.length / 4).ceil().clamp(1, best.length))
        .toList()
      ..sort((a, b) => a.offset.compareTo(b.offset));
    final mid = keep.length ~/ 2;
    return keep.length.isOdd
        ? keep[mid].offset
        : (keep[mid - 1].offset + keep[mid].offset) / 2;
  }

  /// Lowest round trip seen, in ms. Half of it bounds the offset error.
  int get bestRttMs {
    if (_samples.isEmpty) return 0;
    return _samples.map((s) => s.rtt).reduce((a, b) => a < b ? a : b);
  }

  int toServer(int localMs) => (localMs + offsetMs).round();
  int toLocal(int serverMs) => (serverMs - offsetMs).round();

  void reset() => _samples.clear();
}

class _Sample {
  final double offset;
  final int rtt;
  const _Sample(this.offset, this.rtt);
}
