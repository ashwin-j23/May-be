import 'package:flutter/foundation.dart';

class PlatformConfig {
  static String get _redirectScheme => 'maybe';

  static String get _webRedirectBase => 'https://maybe.app/callback';

  static String get _mobileRedirectBase => '$_redirectScheme://callback';

  static String get _redirectBase {
    if (kIsWeb) return _webRedirectBase;
    return _mobileRedirectBase;
  }

  static final spotify = PlatformSpec(
    id: 'spotify',
    name: 'Spotify',
    authRedirectUri: '$_redirectBase/spotify',
    clientId: 'YOUR_SPOTIFY_CLIENT_ID',
    scopes: [
      'user-read-private',
      'user-read-email',
      'playlist-read-private',
      'playlist-read-collaborative',
      'user-library-read',
      'user-follow-read',
    ],
  );

  static final youtubeMusic = PlatformSpec(
    id: 'youtube_music',
    name: 'YouTube Music',
    authRedirectUri: '$_redirectBase/youtube_music',
    clientId: 'YOUR_YTM_CLIENT_ID',
    scopes: ['https://www.googleapis.com/auth/youtube.readonly'],
  );

  static final appleMusic = PlatformSpec(
    id: 'apple_music',
    name: 'Apple Music',
    authRedirectUri: '$_redirectBase/apple_music',
    developerToken: 'YOUR_APPLE_DEVELOPER_TOKEN',
    teamId: 'YOUR_TEAM_ID',
    keyId: 'YOUR_KEY_ID',
  );

  static final all = [spotify, youtubeMusic, appleMusic];
}

class PlatformSpec {
  final String id;
  final String name;
  final String authRedirectUri;
  final String? clientId;
  final List<String>? scopes;
  final String? developerToken;
  final String? teamId;
  final String? keyId;

  const PlatformSpec({
    required this.id,
    required this.name,
    required this.authRedirectUri,
    this.clientId,
    this.scopes,
    this.developerToken,
    this.teamId,
    this.keyId,
  });

  String get authUrl {
    switch (id) {
      case 'spotify':
        return 'https://accounts.spotify.com/authorize';
      case 'youtube_music':
        return 'https://accounts.google.com/o/oauth2/v2/auth';
      case 'apple_music':
        return 'https://music.apple.com/authorize';
      default:
        return '';
    }
  }

  String get tokenUrl {
    switch (id) {
      case 'spotify':
        return 'https://accounts.spotify.com/api/token';
      case 'youtube_music':
        return 'https://oauth2.googleapis.com/token';
      default:
        return '';
    }
  }

  String get apiBaseUrl {
    switch (id) {
      case 'spotify':
        return 'https://api.spotify.com/v1';
      case 'youtube_music':
        return 'https://music.youtube.com/youtubei/v1';
      case 'apple_music':
        return 'https://api.music.apple.com/v1';
      default:
        return '';
    }
  }
}
