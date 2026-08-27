import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/core/audio/web_audio_engine.dart';

void main() {
  group('WebAudioEngine', () {
    test('can be instantiated', () {
      final engine = WebAudioEngine();
      expect(engine, isA<WebAudioEngine>());
    });

    test('dispose does not throw', () {
      final engine = WebAudioEngine();
      expect(() => engine.dispose(), returnsNormally);
    });
  });
}
