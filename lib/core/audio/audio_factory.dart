import 'package:flutter/foundation.dart';
import 'package:audio_service/audio_service.dart';
import 'audio_handler.dart';
import 'web_audio_engine.dart';
import 'audio_service_init.dart';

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

    _handler = SoundBridgeAudioHandler();
    await _handler!.initialize();
    return _handler!;
  }

  static WebAudioEngine? getWebEngine() {
    if (kIsWeb) {
      _webEngine ??= WebAudioEngine();
      return _webEngine;
    }
    return null;
  }

  static bool get isInitialized => _initialized;

  static Future<void> reset() async {
    await _handler?.onTaskRemoved();
    _handler = null;
    _webEngine?.dispose();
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
