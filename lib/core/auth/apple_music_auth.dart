import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../shared/constants/app_config.dart';
import '../../shared/models/token_set.dart' as models;
import '../../shared/models/unified.dart';
import '../auth/token_vault.dart';
import 'auth_result.dart';

class AppleMusicAuthService {
  final TokenVault _vault;
  final FlutterSecureStorage _storage;

  AppleMusicAuthService(this._vault, this._storage);

  Future<AuthResult> authenticate(String userToken) async {
    try {
      if (AppConfig.current.appleDeveloperToken.isEmpty) {
        return AuthResult.failure(
          'Apple Music developer token is not configured. Set a valid developer token in AppConfig.',
        );
      }

      final backendTokens = await _exchangeForAppleTokens(userToken);

      await _vault.saveTokens('apple_music', backendTokens);

      if (kDebugMode) {
        debugPrint('Apple Music auth success');
      }

      return AuthResult.success(backendTokens);
    } catch (e) {
      return AuthResult.failure('Unexpected error: $e');
    }
  }

  Future<models.TokenSet> _exchangeForAppleTokens(String userToken) async {
    final response = await http.post(
      Uri.parse('${AppConfig.current.baseUrl}/oauth/apple/token'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'user_token': userToken,
        'developer_token': AppConfig.current.appleDeveloperToken,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(
          'Failed to exchange Apple Music tokens: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final expiresIn = data['expires_in'] as int? ?? 15552000;

    return models.TokenSet(
      accessToken: userToken,
      refreshToken: data['refresh_token'] as String?,
      expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
    );
  }

  Future<void> logout() async {
    await _vault.deleteTokens('apple_music');
  }

  Future<models.TokenSet?> getValidTokens() async {
    final tokens = await _vault.getTokens('apple_music');
    if (tokens == null) return null;

    if (tokens.isExpired) {
      await _vault.deleteTokens('apple_music');
      return null;
    }

    return tokens;
  }
}
