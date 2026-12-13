import 'package:flutter/foundation.dart';

class AppConfig {
  final String appName;
  final String baseUrl;
  final String spotifyClientId;
  final String ytmClientId;
  final String googleClientSecret;
  final String appleDeveloperToken;
  final String appleTeamId;
  final String appleKeyId;
  final bool enableLogging;
  final bool enableAnalytics;
  final String sentryDsn;

  const AppConfig({
    required this.appName,
    required this.baseUrl,
    required this.spotifyClientId,
    required this.ytmClientId,
    required this.googleClientSecret,
    required this.appleDeveloperToken,
    required this.appleTeamId,
    required this.appleKeyId,
    required this.enableLogging,
    required this.enableAnalytics,
    required this.sentryDsn,
  });

  static const development = AppConfig(
    appName: 'SoundBridge Dev',
    baseUrl: 'https://api-staging.maybe.app',
    spotifyClientId: 'DEV_SPOTIFY_CLIENT_ID',
    ytmClientId: 'DEV_YTM_CLIENT_ID',
    googleClientSecret: 'DEV_GOOGLE_CLIENT_SECRET',
    appleDeveloperToken: 'DEV_APPLE_DEVELOPER_TOKEN',
    appleTeamId: 'DEV_TEAM_ID',
    appleKeyId: 'DEV_KEY_ID',
    enableLogging: true,
    enableAnalytics: false,
    sentryDsn: '',
  );

  static const staging = AppConfig(
    appName: 'SoundBridge Staging',
    baseUrl: 'https://api-staging.maybe.app',
    spotifyClientId: 'STAGING_SPOTIFY_CLIENT_ID',
    ytmClientId: 'STAGING_YTM_CLIENT_ID',
    googleClientSecret: 'STAGING_GOOGLE_CLIENT_SECRET',
    appleDeveloperToken: 'STAGING_APPLE_DEVELOPER_TOKEN',
    appleTeamId: 'STAGING_TEAM_ID',
    appleKeyId: 'STAGING_KEY_ID',
    enableLogging: true,
    enableAnalytics: true,
    sentryDsn: 'STAGING_SENTRY_DSN',
  );

  static const production = AppConfig(
    appName: 'SoundBridge',
    baseUrl: 'https://api.maybe.app',
    spotifyClientId: 'PROD_SPOTIFY_CLIENT_ID',
    ytmClientId: 'PROD_YTM_CLIENT_ID',
    googleClientSecret: 'PROD_GOOGLE_CLIENT_SECRET',
    appleDeveloperToken: 'PROD_APPLE_DEVELOPER_TOKEN',
    appleTeamId: 'PROD_TEAM_ID',
    appleKeyId: 'PROD_KEY_ID',
    enableLogging: false,
    enableAnalytics: true,
    sentryDsn: 'PROD_SENTRY_DSN',
  );

  static AppConfig get current {
    if (kReleaseMode) {
      return production;
    } else if (const String.fromEnvironment('FLUTTER_ENV') == 'staging') {
      return staging;
    }
    return development;
  }
}
