import 'dart:async';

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

  /// Loads run one after another, so a fast skip can never leave the engine
  /// holding a different track than the last one asked for.
  Future<void> _loadChain = Future.value();
  String? _wantedTrackId;

  @override
  Future<void> init() async {
    if (_soloud.isInitialized) return;
    // A small buffer keeps position readings fine-grained (about 12 ms).
    await _soloud.init(bufferSize: 512, lowLatency: true);
  }

  @override
  String? get loadedTrackId => _trackId;

  @override
  Future<void> load(GroupTrack track) {
    _wantedTrackId = track.id;
    final next = _loadChain.catchError((_) {}).then((_) => _loadNow(track));
    _loadChain = next;
    return next;
  }

  Future<void> _loadNow(GroupTrack track) async {
    // A newer load was asked for while this one waited: skip it.
    if (_wantedTrackId != track.id) return;
    if (_trackId == track.id && _source != null) return;
    await unload();
    final source = await _soloud.loadUrl(track.streamUrl, mode: LoadMode.disk);
    if (_wantedTrackId != track.id) {
      await _soloud.disposeSource(source);
      return;
    }
    _source = source;
    _trackId = track.id;
    _newVoice(Duration.zero, paused: true);
    AudioLogger.i('Group engine loaded ${track.id}');
  }

  /// Creates a voice for the loaded source. Per-sound filters must be set up
  /// before play, so the bass filter is applied here.
  void _newVoice(Duration at, {required bool paused}) {
    final source = _source;
    if (source == null) return;
    _setUpFilter(source);
    final h = _soloud.play(source, paused: true, volume: _mix.volume);
    _handle = h;
    _soloud.setPanAbsolute(h, _mix.panLeft, _mix.panRight);
    _soloud.setRelativePlaySpeed(h, _rate);
    _tuneFilter(h);
    if (at > Duration.zero) _soloud.seek(h, at);
    if (!paused) _soloud.setPause(h, false);
  }

  void _setUpFilter(AudioSource source) {
    final filter = source.filters.biquadResonantFilter;
    try {
      final wantLowPass = _mix.lowPassHz != null;
      if (wantLowPass && !filter.isActive) filter.activate();
      if (!wantLowPass && filter.isActive) filter.deactivate();
    } catch (e) {
      // Per-sound filters are not available on every platform (web).
      AudioLogger.w('Bass filter unavailable: $e');
    }
  }

  void _tuneFilter(SoundHandle h) {
    final source = _source;
    final cutoff = _mix.lowPassHz;
    if (source == null || cutoff == null) return;
    final filter = source.filters.biquadResonantFilter;
    try {
      filter.type(soundHandle: h).value = 0; // Low-pass.
      filter.frequency(soundHandle: h).value = cutoff;
      filter.resonance(soundHandle: h).value = 1.2;
    } catch (e) {
      AudioLogger.w('Bass filter unavailable: $e');
    }
  }

  /// The current voice. SoLoud frees a voice when its file ends, so it is
  /// re-created here, which lets a finished track play again.
  SoundHandle? _voice() {
    final h = _handle;
    if (h != null && _soloud.getIsValidVoiceHandle(h)) return h;
    if (_source == null) return null;
    _newVoice(Duration.zero, paused: true);
    return _handle;
  }

  @override
  void start(int positionMs) {
    final h = _voice();
    if (h == null) return;
    _soloud.seek(h, Duration(milliseconds: positionMs < 0 ? 0 : positionMs));
    _soloud.setPause(h, false);
    _playing = true;
  }

  @override
  void pause() {
    _playing = false;
    final h = _handle;
    if (h == null || !_soloud.getIsValidVoiceHandle(h)) return;
    _soloud.setPause(h, true);
  }

  @override
  void seek(int positionMs) {
    final h = _voice();
    if (h == null) return;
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
    final filterChanged = (mix.lowPassHz == null) != (_mix.lowPassHz == null);
    _mix = mix;
    final h = _handle;
    if (h == null || !_soloud.getIsValidVoiceHandle(h)) return;
    if (filterChanged) {
      // Filters only attach to new voices: swap the voice in place.
      final at = _soloud.getPosition(h);
      final paused = _soloud.getPause(h);
      unawaited(_soloud.stop(h));
      _newVoice(at, paused: paused);
      return;
    }
    _soloud.setVolume(h, mix.volume);
    _soloud.setPanAbsolute(h, mix.panLeft, mix.panRight);
    _tuneFilter(h);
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
    _wantedTrackId = null;
    await unload();
  }
}
