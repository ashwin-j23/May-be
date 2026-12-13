import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../shared/constants/app_config.dart';
import '../../shared/models/token_set.dart' as models;
import '../../shared/models/unified.dart';
import '../auth/token_vault.dart';
import 'auth_result.dart';

class YouTubeMusicAuthService {
  static const String _redirectUri = 'maybe://callback/youtube';
  static const String _authorizationEndpoint =
      'https://accounts.google.com/o/oauth2/v2/auth';
  static const String _tokenEndpoint = 'https://oauth2.googleapis.com/token';
  static const String _youtubeScope =
      'https://www.googleapis.com/auth/youtube.readonly';

  final FlutterAppAuth _appAuth = const FlutterAppAuth();
  final TokenVault _vault;
  final FlutterSecureStorage _storage;

  YouTubeMusicAuthService(this._vault, this._storage);

  Future<AuthResult> authenticate() async {
    try {
      if (AppConfig.current.ytmClientId.contains('DEV_') ||
          AppConfig.current.ytmClientId.contains('YOUR_')) {
        return AuthResult.failure(
          'YouTube Music client ID is not configured. Set a valid client ID in AppConfig.',
        );
      }

      final request = AuthorizationTokenRequest(
        AppConfig.current.ytmClientId,
        _redirectUri,
        clientSecret: AppConfig.current.googleClientSecret,
        serviceConfiguration: const AuthorizationServiceConfiguration(
          authorizationEndpoint: _authorizationEndpoint,
          tokenEndpoint: _tokenEndpoint,
        ),
        scopes: [_youtubeScope, 'openid', 'profile', 'email'],
      );

      final result = await _appAuth.authorizeAndExchangeCode(request);

      if (result == null || result.accessToken == null) {
        return AuthResult.failure('No access token received from Google');
      }

      final backendTokens = await _exchangeForYoutubeTokens(
        result.idToken ?? '',
        result.accessToken!,
      );

      await _vault.saveTokens('youtube_music', backendTokens);

      if (kDebugMode) {
        debugPrint('YouTube Music auth success');
      }

      return AuthResult.success(backendTokens);
    } on FormatException catch (e) {
      return AuthResult.failure('Invalid response from Google: ${e.message}');
    } on PlatformException catch (e) {
      return AuthResult.failure(
          'Authentication cancelled or failed: ${e.message}');
    } catch (e) {
      return AuthResult.failure('Unexpected error: $e');
    }
  }

  Future<models.TokenSet> _exchangeForYoutubeTokens(
    String idToken,
    String accessToken,
  ) async {
    final response = await http.post(
      Uri.parse('${AppConfig.current.baseUrl}/oauth/youtube/token'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'google_id_token': idToken,
        'google_access_token': accessToken,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to exchange Google tokens: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final expiresIn = data['expires_in'] as int? ?? 3600;

    return models.TokenSet(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String?,
      expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
    );
  }

  Future<void> logout() async {
    await _vault.deleteTokens('youtube_music');
  }

  Future<models.TokenSet?> getValidTokens() async {
    final tokens = await _vault.getTokens('youtube_music');
    if (tokens == null) return null;

    if (tokens.isExpired && tokens.refreshToken != null) {
      return await _refreshAccessToken(tokens.refreshToken!);
    }

    if (tokens.isExpired) {
      await _vault.deleteTokens('youtube_music');
      return null;
    }

    return tokens;
  }

  Future<models.TokenSet?> _refreshAccessToken(String refreshToken) async {
    try {
      final response = await http.post(
        Uri.parse('${AppConfig.current.baseUrl}/oauth/youtube/refresh'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': refreshToken}),
      );

      if (response.statusCode != 200) {
        await _vault.deleteTokens('youtube_music');
        return null;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final expiresIn = data['expires_in'] as int? ?? 3600;

      final tokenSet = models.TokenSet(
        accessToken: data['access_token'] as String,
        refreshToken: data['refresh_token'] as String? ?? refreshToken,
        expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
      );

      await _vault.saveTokens('youtube_music', tokenSet);
      return tokenSet;
    } catch (_) {
      await _vault.deleteTokens('youtube_music');
      return null;
    }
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
}
