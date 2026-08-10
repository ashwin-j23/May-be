import 'package:flutter/foundation.dart';
import 'audio_handler.dart';
import 'web_audio_engine.dart';
import 'audio_service_init.dart';

class AudioFactory {
  static SoundBridgeAudioHandler? _handler;
  static WebAudioEngine? _webEngine;

  static Future<SoundBridgeAudioHandler> getAudioHandler() async {
    if (_handler != null) return _handler!;
    
    await initAudioService();
    _handler = SoundBridgeAudioHandler();
    return _handler!;
  }

  static WebAudioEngine? getWebEngine() {
    if (kIsWeb) {
      _webEngine ??= WebAudioEngine();
      return _webEngine;
    }
    return null;
  }

  static void dispose() {
    _handler = null;
    _webEngine?.dispose();
    _webEngine = null;
  }
}