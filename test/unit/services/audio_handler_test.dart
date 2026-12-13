import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/audio/audio_handler.dart';

import '../../helpers/mock_audio_channels.dart';

void main() {
  setUpAll(mockAudioPlatformChannels);

  group('SoundBridgeAudioHandler', () {
    test('is a singleton', () {
      expect(SoundBridgeAudioHandler(), same(SoundBridgeAudioHandler.instance));
    });

    test('exposes the underlying player and its streams', () {
      final handler = SoundBridgeAudioHandler();
      expect(handler.player, isNotNull);
      expect(handler.positionStream, isNotNull);
      expect(handler.durationStream, isNotNull);
    });

    test('starts with an empty queue and no current track', () async {
      final handler = SoundBridgeAudioHandler();
      expect(await handler.queueStream.first, isEmpty);
      expect(await handler.currentIndexStream.first, -1);
      expect(await handler.currentTrackStream.first, isNull);
    });
  });
}
