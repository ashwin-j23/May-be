import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'web_audio_engine_web.dart';
import 'web_audio_engine_stub.dart';

abstract class WebAudioEngine {
  Future<void> init();
  Future<void> play(String url);
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> setVolume(double volume);
  Uint8List? getFrequencyData();
  Stream<double> get positionStream;
  Stream<Duration?> get durationStream;
  Stream<PlaybackState> get playbackStateStream;
  void dispose();
}

class PlaybackState {
  final bool playing;
  final Duration position;
  final Duration? duration;
  final double volume;

  PlaybackState({
    required this.playing,
    required this.position,
    this.duration,
    this.volume = 1.0,
  });
}

WebAudioEngine getWebAudioEngine() =>
    kIsWeb ? WebAudioEngineWeb() : WebAudioEngineStub();
