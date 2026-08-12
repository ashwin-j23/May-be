import 'dart:typed_data';
import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;
import '../../shared/utils/logger.dart';

class WebAudioEngine {
  web.AudioContext? _audioContext;
  web.AudioBufferSourceNode? _source;
  web.GainNode? _gainNode;
  web.AnalyserNode? _analyser;
  final List<web.BiquadFilterNode> _equalizer = [];
  web.MediaElementAudioSourceNode? _mediaSource;

  WebAudioEngine() {
    _initAudioContext();
  }

  Future<void> _initAudioContext() async {
    try {
      _audioContext = web.AudioContext();
      _gainNode = _audioContext!.createGain();
      _analyser = _audioContext!.createAnalyser();
      _analyser!.fftSize = 256;
      _analyser!.smoothingTimeConstant = 0.8;

      for (int i = 0; i < 10; i++) {
        final filter = _audioContext!.createBiquadFilter();
        filter.type = 'peaking';
        _equalizer.add(filter);
      }

      web.AudioNode? lastNode = _gainNode;
      for (final filter in _equalizer.reversed) {
        filter.connect(lastNode!);
        lastNode = filter;
      }
      _analyser!.connect(_audioContext!.destination);

      AudioLogger.i('Web audio context initialized');
    } catch (e, stackTrace) {
      AudioLogger.e('Web audio context init failed',
          error: e, stackTrace: stackTrace);
    }
  }

  Future<void> play(String url) async {
    if (_audioContext == null) await _initAudioContext();
    if (_audioContext == null) return;

    try {
      stop();

      final audio = web.HTMLAudioElement()
        ..src = url
        ..crossOrigin = 'anonymous'
        ..preload = 'auto';

      _mediaSource = _audioContext!.createMediaElementSource(audio);

      _mediaSource!.connect(_equalizer.first);
      audio.play();

      AudioLogger.i('Web audio playback started: $url');
    } catch (e, stackTrace) {
      AudioLogger.e('Web audio playback failed',
          error: e, stackTrace: stackTrace);
    }
  }

  Future<void> playBuffer(Uint8List bytes) async {
    if (_audioContext == null) await _initAudioContext();
    if (_audioContext == null) return;

    try {
      stop();

      final blob = web.Blob([bytes.toJS].toJS);
      final url = web.URL.createObjectURL(blob);

      final audio = web.HTMLAudioElement()
        ..src = url
        ..crossOrigin = 'anonymous'
        ..preload = 'auto';

      _mediaSource = _audioContext!.createMediaElementSource(audio);

      _mediaSource!.connect(_equalizer.first);
      audio.play();

      AudioLogger.i('Web audio buffer playback started');
    } catch (e, stackTrace) {
      AudioLogger.e('Web audio buffer playback failed',
          error: e, stackTrace: stackTrace);
    }
  }

  void pause() {
    _audioContext?.suspend();
    AudioLogger.d('Web audio paused');
  }

  void resume() {
    _audioContext?.resume();
    AudioLogger.d('Web audio resumed');
  }

  void stop() {
    _source?.stop();
    _source = null;
    _mediaSource?.disconnect();
    _mediaSource = null;
    AudioLogger.d('Web audio stopped');
  }

  void setVolume(double volume) {
    _gainNode?.gain.value = volume.clamp(0.0, 1.0);
  }

  void setEqualizerBands(List<double> gains) {
    final frequencies = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];

    for (int i = 0; i < _equalizer.length && i < gains.length; i++) {
      final filter = _equalizer[i];
      filter.frequency.value = frequencies[i].toDouble();
      filter.gain.value = gains[i].clamp(-12.0, 12.0);
      filter.Q.value = 1.4;
    }
  }

  Uint8List getFrequencyData() {
    if (_analyser == null) return Uint8List(0);

    final dataArray = Uint8List(_analyser!.frequencyBinCount);
    _analyser!.getByteFrequencyData(dataArray.toJS);
    return dataArray;
  }

  double get currentTime =>
      _audioContext?.currentTime.toDouble() ?? 0.0;

  Future<void> dispose() async {
    stop();
    _equalizer.clear();
    _audioContext?.close();
    _audioContext = null;
    AudioLogger.i('Web audio engine disposed');
  }
}