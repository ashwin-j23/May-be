import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/audio/web_audio_engine.dart';
import 'package:maybe/core/audio/web_audio_engine_stub.dart';

void main() {
  group('getWebAudioEngine', () {
    test('returns the no-op stub outside the browser', () {
      expect(getWebAudioEngine(), isA<WebAudioEngineStub>());
    });
  });

  group('WebAudioEngineStub', () {
    final engine = WebAudioEngineStub();

    test('playback controls complete without error', () async {
      await engine.init();
      await engine.play('https://example.com/a.mp3');
      await engine.seek(const Duration(seconds: 5));
      await engine.setVolume(0.5);
      await engine.pause();
      await engine.stop();
    });

    test('exposes no frequency data and empty streams', () async {
      expect(engine.getFrequencyData(), isNull);
      expect(await engine.positionStream.isEmpty, isTrue);
      expect(await engine.durationStream.isEmpty, isTrue);
      expect(await engine.playbackStateStream.isEmpty, isTrue);
    });

    test('dispose does not throw', () {
      expect(engine.dispose, returnsNormally);
    });
  });

  group('PlaybackState', () {
    test('defaults volume to full', () {
      final state = PlaybackState(playing: true, position: Duration.zero);
      expect(state.volume, 1.0);
      expect(state.duration, isNull);
    });
  });
}
