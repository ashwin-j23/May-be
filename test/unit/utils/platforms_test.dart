import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/shared/constants/platforms.dart';

void main() {
  group('Platforms', () {
    test('platformName returns spotify', () {
      expect(platformName(Platform.spotify), 'Spotify');
    });

    test('platformName returns youtubeMusic', () {
      expect(platformName(Platform.youtubeMusic), 'YouTube Music');
    });

    test('platformName returns appleMusic', () {
      expect(platformName(Platform.appleMusic), 'Apple Music');
    });

    test('platformName returns unknown', () {
      expect(platformName(Platform.unknown), 'Unknown');
    });
  });
}
