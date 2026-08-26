import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/audio/gapless_player.dart';

void main() {
  group('GaplessPlayer', () {
    test('can be instantiated', () {
      final player = GaplessPlayer();
      expect(player, isA<GaplessPlayer>());
    });
  });
}
