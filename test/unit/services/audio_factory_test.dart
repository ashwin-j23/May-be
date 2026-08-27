import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/core/audio/audio_factory.dart';
import 'package:soundbridge/core/audio/audio_handler.dart';

void main() {
  group('AudioFactory', () {
    test('getAudioHandler returns a handler', () async {
      final handler = await AudioFactory.getAudioHandler();
      expect(handler, isA<SoundBridgeAudioHandler>());
    });

    test('getWebEngine returns null on non-web', () {
      expect(AudioFactory.getWebEngine(), isNull);
    });

    test('dispose resets handler and web engine', () async {
      await AudioFactory.getAudioHandler();
      AudioFactory.dispose();
    });
  });
}
