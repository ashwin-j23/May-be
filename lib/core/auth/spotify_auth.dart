import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../shared/constants/app_config.dart';
import '../../shared/models/token_set.dart' as models;
import '../../shared/models/unified.dart';
import 'token_vault.dart';

class SpotifyAuthResult {
  final TokenSet? tokens;
  final String? error;

  const SpotifyAuthResult._({this.tokens, this.error});

  factory SpotifyAuthResult.success(TokenSet tokens) =>
      SpotifyAuthResult._(tokens: tokens);
  factory SpotifyAuthResult.failure(String error) =>
      SpotifyAuthResult._(error: error);

  bool get isSuccess => tokens != null;
  bool get isFailure => error != null;
}

class SpotifyAuthService {
  static String get _clientId => AppConfig.current.spotifyClientId;
  static const String _redirectUri = 'maybe://callback/spotify';
  static const List<String> _scopes = [
    'user-read-private',
    'user-read-email',
    'playlist-read-private',
    'playlist-read-collaborative',
    'user-library-read',
    'user-follow-read',
  ];

  static const String _authorizationEndpoint =
      'https://accounts.spotify.com/authorize';
  static const String _tokenEndpoint = 'https://accounts.spotify.com/api/token';

  final FlutterAppAuth _appAuth = const FlutterAppAuth();
  final TokenVault _vault;
  final FlutterSecureStorage _storage;

  SpotifyAuthService(this._vault, this._storage);

  Future<SpotifyAuthResult> authenticate() async {
    try {
      if (_clientId.contains('DEV_') || _clientId.contains('YOUR_')) {
        return SpotifyAuthResult.failure(
          'Spotify client ID is not configured. Set a valid client ID in AppConfig.',
        );
      }

      final codeVerifier = _generateRandomString(128);
      final codeChallenge = await _generateCodeChallenge(codeVerifier);

      final request = AuthorizationTokenRequest(_clientId, _redirectUri,
          clientSecret: null,
          serviceConfiguration: const AuthorizationServiceConfiguration(
            authorizationEndpoint: _authorizationEndpoint,
            tokenEndpoint: _tokenEndpoint,
          ),
          scopes: _scopes);

      final result = await _appAuth.authorizeAndExchangeCode(request);

      if (result == null || result.accessToken == null) {
        return SpotifyAuthResult.failure(
            'No access token received from Spotify');
      }

      final expiresAt = _computeExpiry(result.accessTokenExpirationDateTime);

      final tokenSet = models.TokenSet(
        accessToken: result.accessToken!,
        refreshToken: result.refreshToken,
        expiresAt: expiresAt,
      );

      await _vault.saveTokens('spotify', tokenSet);

      if (kDebugMode) {
        _logAuthSuccess(tokenSet);
      }

      return SpotifyAuthResult.success(tokenSet);
    } on FormatException catch (e) {
      return SpotifyAuthResult.failure(
          'Invalid response from Spotify: ${e.message}');
    } on PlatformException catch (e) {
      return SpotifyAuthResult.failure(
          'Authentication cancelled or failed: ${e.message}');
    } catch (e) {
      return SpotifyAuthResult.failure('Unexpected error: $e');
    }
  }

  Future<void> logout() async {
    await _vault.deleteTokens('spotify');
  }

  Future<TokenSet?> getValidTokens() async {
    final tokens = await _vault.getTokens('spotify');
    if (tokens == null) return null;

    if (tokens.isExpired && tokens.refreshToken != null) {
      return await _refreshAccessToken(tokens.refreshToken!);
    }

    if (tokens.isExpired) {
      await _vault.deleteTokens('spotify');
      return null;
    }

    return tokens;
  }

  Future<TokenSet?> _refreshAccessToken(String refreshToken) async {
    try {
      final result = await _appAuth.token(TokenRequest(
        _clientId,
        _redirectUri,
        clientSecret: null,
        refreshToken: refreshToken,
        serviceConfiguration: const AuthorizationServiceConfiguration(
          authorizationEndpoint: _authorizationEndpoint,
          tokenEndpoint: _tokenEndpoint,
        ),
      ));

      if (result?.accessToken == null) {
        await _vault.deleteTokens('spotify');
        return null;
      }

      final expiresAt = _computeExpiry(result!.accessTokenExpirationDateTime);

      final tokenSet = models.TokenSet(
        accessToken: result.accessToken!,
        refreshToken: result.refreshToken ?? refreshToken,
        expiresAt: expiresAt,
      );

      await _vault.saveTokens('spotify', tokenSet);
      return tokenSet;
    } on PlatformException catch (_) {
      await _vault.deleteTokens('spotify');
      return null;
    } catch (_) {
      await _vault.deleteTokens('spotify');
      return null;
    }
  }

  DateTime _computeExpiry(DateTime? expirationDateTime) {
    if (expirationDateTime != null &&
        expirationDateTime.isAfter(DateTime.now())) {
      return expirationDateTime;
    }
    return DateTime.now().add(const Duration(seconds: 3600));
  }

  String _generateRandomString(int length) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final random = Random.secure();
    return List.generate(length, (_) => chars[random.nextInt(chars.length)])
        .join();
  }

  Future<String> _generateCodeChallenge(String verifier) async {
    final bytes = utf8.encode(verifier);
    final digest = sha256.convert(bytes);
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }

  void _logAuthSuccess(models.TokenSet tokens) {
    mask(s) => s.length > 8 ? '${s.substring(0, 8)}...' : s;
    debugPrint(
        'Spotify auth success: access=${mask(tokens.accessToken)}, refresh=${mask(tokens.refreshToken ?? '')}');
  }
}
