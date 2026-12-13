import 'package:flutter_soloud/flutter_soloud.dart';

import '../../../shared/utils/logger.dart';
import '../models/group_models.dart';
import '../sync/role_mix.dart';
import 'group_audio_engine.dart';

/// [GroupAudioEngine] on SoLoud. Unlike just_audio it gives per-voice pan
/// (left and right roles), relative speed (drift nudging), a precise position
/// and per-sound filters (bass role).
class SoLoudGroupEngine implements GroupAudioEngine {
  final SoLoud _soloud = SoLoud.instance;
  AudioSource? _source;
  SoundHandle? _handle;
  String? _trackId;
  RoleMix _mix = RoleMix.of(SpeakerRole.stereo);
  double _rate = 1;
  bool _playing = false;

  @override
  Future<void> init() async {
    if (_soloud.isInitialized) return;
    // A small buffer keeps position readings fine-grained (about 12 ms).
    await _soloud.init(bufferSize: 512, lowLatency: true);
  }

  @override
  String? get loadedTrackId => _trackId;

  @override
  Future<void> load(GroupTrack track) async {
    if (_trackId == track.id && _source != null) return;
    await unload();
    final source = await _soloud.loadUrl(track.streamUrl, mode: LoadMode.disk);
    _source = source;
    _trackId = track.id;
    _handle = _soloud.play(source, paused: true, volume: _mix.volume);
    _playing = false;
    _applyMixToHandle();
    AudioLogger.i('Group engine loaded ${track.id}');
  }

  @override
  void start(int positionMs) {
    final h = _handle;
    if (h == null || !_soloud.getIsValidVoiceHandle(h)) return;
    _soloud.seek(h, Duration(milliseconds: positionMs));
    _soloud.setPause(h, false);
    _playing = true;
  }

  @override
  void pause() {
    final h = _handle;
    if (h == null || !_soloud.getIsValidVoiceHandle(h)) return;
    _soloud.setPause(h, true);
    _playing = false;
  }

  @override
  void seek(int positionMs) {
    final h = _handle;
    if (h == null || !_soloud.getIsValidVoiceHandle(h)) return;
    _soloud.seek(h, Duration(milliseconds: positionMs < 0 ? 0 : positionMs));
  }

  @override
  bool get isPlaying => _playing;

  @override
  int get positionMs {
    final h = _handle;
    if (h == null || !_soloud.getIsValidVoiceHandle(h)) return 0;
    return _soloud.getPosition(h).inMilliseconds;
  }

  @override
  void setRate(double rate) {
    if ((rate - _rate).abs() < 0.0005) return;
    _rate = rate;
    final h = _handle;
    if (h == null || !_soloud.getIsValidVoiceHandle(h)) return;
    _soloud.setRelativePlaySpeed(h, rate);
  }

  @override
  void applyMix(RoleMix mix) {
    if (mix == _mix) return;
    _mix = mix;
    _applyMixToHandle();
  }

  void _applyMixToHandle() {
    final h = _handle;
    final source = _source;
    if (h == null || source == null || !_soloud.getIsValidVoiceHandle(h))
      return;
    _soloud.setVolume(h, _mix.volume);
    _soloud.setPanAbsolute(h, _mix.panLeft, _mix.panRight);
    _soloud.setRelativePlaySpeed(h, _rate);
    final filter = source.filters.biquadResonantFilter;
    final cutoff = _mix.lowPassHz;
    try {
      if (cutoff == null) {
        if (filter.isActive) filter.deactivate();
      } else {
        if (!filter.isActive) filter.activate();
        filter.type(soundHandle: h).value = 0; // Low-pass.
        filter.frequency(soundHandle: h).value = cutoff;
        filter.resonance(soundHandle: h).value = 1.2;
      }
    } catch (e) {
      // Per-sound filters are not available on every platform (web).
      AudioLogger.w('Bass filter unavailable: $e');
    }
  }

  @override
  Future<void> unload() async {
    final h = _handle;
    final source = _source;
    _handle = null;
    _source = null;
    _trackId = null;
    _playing = false;
    if (h != null && _soloud.getIsValidVoiceHandle(h)) await _soloud.stop(h);
    if (source != null) await _soloud.disposeSource(source);
  }

  @override
  Future<void> dispose() async {
    await unload();
  }
}
