import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/core/audio/audio_handler.dart';

void main() {
  group('SoundBridgeAudioHandler', () {
    test('can be instantiated', () {
      final handler = SoundBridgeAudioHandler();
      expect(handler, isA<SoundBridgeAudioHandler>());
    });

    test('player getter returns AudioPlayer', () {
      final handler = SoundBridgeAudioHandler();
      expect(handler.player, isNotNull);
    });

    test('positionStream returns stream', () {
      final handler = SoundBridgeAudioHandler();
      expect(handler.positionStream, isNotNull);
    });

    test('durationStream returns stream', () {
      final handler = SoundBridgeAudioHandler();
      expect(handler.durationStream, isNotNull);
    });

    test('playbackEventStream returns stream', () {
      final handler = SoundBridgeAudioHandler();
      expect(handler.playbackEventStream, isNotNull);
    });
  });
}
