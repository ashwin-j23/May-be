import 'package:flutter/foundation.dart';
import 'package:audio_service/audio_service.dart';
import 'audio_handler.dart';
import 'audio_service_init.dart';
import 'web_audio_engine.dart';

class AudioFactory {
  static SoundBridgeAudioHandler? _handler;
  static WebAudioEngine? _webEngine;
  static bool _initialized = false;

  static Future<SoundBridgeAudioHandler> getAudioHandler() async {
    if (_handler != null) return _handler!;

    if (!_initialized) {
      await initAudioService();
      _initialized = true;
    }

    _handler = SoundBridgeAudioHandler.instance;
    return _handler!;
  }

  static WebAudioEngine? getWebEngine() {
    if (_webEngine == null && kIsWeb) {
      _webEngine = getWebAudioEngine();
    }
    return _webEngine;
  }

  static bool get isInitialized => _initialized;

  static Future<void> reset() async {
    await _handler?.onTaskRemoved();
    _webEngine?.dispose();
    _handler = null;
    _webEngine = null;
    _initialized = false;
  }

  static void dispose() {
    _handler = null;
    _webEngine?.dispose();
    _webEngine = null;
    _initialized = false;
  }
}
