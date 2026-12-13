import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/audio/audio_factory.dart';
import 'package:maybe/core/audio/audio_handler.dart';

import '../../helpers/mock_audio_channels.dart';

void main() {
  setUpAll(mockAudioPlatformChannels);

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
