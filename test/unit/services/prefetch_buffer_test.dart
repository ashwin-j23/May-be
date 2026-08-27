import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/core/audio/prefetch_buffer.dart';

void main() {
  group('PrefetchBuffer', () {
    test('can be instantiated', () {
      final buffer = PrefetchBuffer();
      expect(buffer, isA<PrefetchBuffer>());
    });
  });
}
