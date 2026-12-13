import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/shared/constants/platforms.dart';

void main() {
  group('PlatformConfig', () {
    test('lists all three platforms', () {
      expect(
        PlatformConfig.all.map((p) => p.id),
        ['spotify', 'youtube_music', 'apple_music'],
      );
    });

    test('uses display names', () {
      expect(PlatformConfig.spotify.name, 'Spotify');
      expect(PlatformConfig.youtubeMusic.name, 'YouTube Music');
      expect(PlatformConfig.appleMusic.name, 'Apple Music');
    });

    test('builds mobile redirect URIs outside the web', () {
      expect(
        PlatformConfig.spotify.authRedirectUri,
        'maybe://callback/spotify',
      );
    });
  });

  group('PlatformSpec', () {
    test('maps known ids to auth, token and API URLs', () {
      expect(PlatformConfig.spotify.authUrl,
          'https://accounts.spotify.com/authorize');
      expect(PlatformConfig.spotify.tokenUrl,
          'https://accounts.spotify.com/api/token');
      expect(PlatformConfig.youtubeMusic.tokenUrl,
          'https://oauth2.googleapis.com/token');
      expect(PlatformConfig.appleMusic.apiBaseUrl,
          'https://api.music.apple.com/v1');
    });

    test('returns empty URLs for unknown ids', () {
      const spec =
          PlatformSpec(id: 'other', name: 'Other', authRedirectUri: '');
      expect(spec.authUrl, isEmpty);
      expect(spec.tokenUrl, isEmpty);
      expect(spec.apiBaseUrl, isEmpty);
    });
  });
}
