import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/audio/gapless_player.dart';

import '../../helpers/mock_audio_channels.dart';

void main() {
  setUpAll(mockAudioPlatformChannels);

  group('GaplessPlayer', () {
    test('can be constructed with the default player', () {
      expect(GaplessPlayer(), isA<GaplessPlayer>());
    });
  });
}
