import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/unified.dart';
import 'token_vault.dart';

class SpotifyAuthService {
  static const _clientId = 'YOUR_SPOTIFY_CLIENT_ID';
  static const _redirectUri = 'soundbridge://callback/spotify';
  static const _scopes = [
    'user-read-private',
    'user-read-email',
    'playlist-read-private',
    'playlist-read-collaborative',
    'user-library-read',
    'user-follow-read',
  ];

  final FlutterAppAuth _appAuth = const FlutterAppAuth();
  final TokenVault _vault;
  final FlutterSecureStorage _storage;

  SpotifyAuthService(this._vault, this._storage);

  Future<TokenSet?> authenticate() async {
    try {
      final codeVerifier = _generateRandomString(128);
      final codeChallenge = _generateCodeChallenge(codeVerifier);

      final AuthorizationTokenRequest request = AuthorizationTokenRequest(
        _clientId,
        _redirectUri,
        clientSecret: null,
        serviceConfiguration: const AuthorizationServiceConfiguration(
          authorizationEndpoint: 'https://accounts.spotify.com/authorize',
          tokenEndpoint: 'https://accounts.spotify.com/api/token',
        ),
        scopes: _scopes,
        codeVerifier: codeVerifier,
        codeChallenge: codeChallenge,
        codeChallengeMethod: 'S256',
      );

      final result = await _appAuth.authorizeAndExchangeCode(request);

      if (result == null || result.accessToken == null) return null;

      final expiresAt = DateTime.now().add(
        Duration(
          seconds:
              result.accessTokenExpirationDateTime?.difference(DateTime.now()).inSeconds ??
                  3600,
        ),
      );

      final tokenSet = TokenSet(
        accessToken: result.accessToken!,
        refreshToken: result.refreshToken,
        expiresAt: expiresAt,
      );

      await _vault.saveTokens('spotify', tokenSet);
      return tokenSet;
    } catch (e) {
      return null;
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
          authorizationEndpoint: 'https://accounts.spotify.com/authorize',
          tokenEndpoint: 'https://accounts.spotify.com/api/token',
        ),
      ));

      if (result?.accessToken == null) return null;

      final expiresAt = DateTime.now().add(
        Duration(
          seconds: result!.accessTokenExpirationDateTime!.difference(DateTime.now()).inSeconds,
        ),
      );

      final tokenSet = TokenSet(
        accessToken: result.accessToken!,
        refreshToken: result.refreshToken ?? refreshToken,
        expiresAt: expiresAt,
      );

      await _vault.saveTokens('spotify', tokenSet);
      return tokenSet;
    } catch (e) {
      await _vault.deleteTokens('spotify');
      return null;
    }
  }

  String _generateRandomString(int length) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final random = Random.secure();
    return List.generate(length, (_) => chars[random.nextInt(chars.length)]).join();
  }

  Future<String> _generateCodeChallenge(String verifier) async {
    final bytes = utf8.encode(verifier);
    final digest = await sha256.convert(bytes).digest();
    return base64Url.encode(digest).replaceAll('=', '');
  }
}