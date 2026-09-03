import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'web_audio_engine.dart';

class WebAudioEngineStub extends WebAudioEngine {
  @override
  Future<void> init() async {}

  @override
  Future<void> play(String url) async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Uint8List? getFrequencyData() => null;

  @override
  Stream<double> get positionStream => const Stream.empty();

  @override
  Stream<Duration?> get durationStream => const Stream.empty();

  @override
  Stream<PlaybackState> get playbackStateStream => const Stream.empty();

  @override
  void dispose() {}
}
