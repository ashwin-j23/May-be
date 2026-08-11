import 'dart:async';

import 'package:soundbridge/shared/utils/result.dart';
import 'backend_api_client.dart';
import 'app_auth_token_provider.dart';
import 'models.dart';

class AppAuthService {
  static const _registerStartPath = '/auth/register/start';
  static const _registerCompletePath = '/auth/register/complete';
  static const _loginStartPath = '/auth/login/start';
  static const _loginCompletePath = '/auth/login/complete';
  static const _verifyPath = '/auth/verify';

  final BackendApiClient _client;
  final AppAuthTokenProvider _tokenProvider;

  AppAuthService(this._client, this._tokenProvider);

  Future<AppResult<ChallengeResponse>> startRegistration(String username) async {
    final result = await _client.post<Map<String, dynamic>>(
      _registerStartPath,
      data: {'username': username},
    );

    return result.map((data) {
      return ChallengeResponse(
        challenge: data['challenge'] as String,
        userId: data['userId'] as String?,
      );
    });
  }

  Future<AppResult<AppToken>> completeRegistration({
    required String username,
    required Map<String, dynamic> credential,
    required String challenge,
  }) async {
    final result = await _client.post<Map<String, dynamic>>(
      _registerCompletePath,
      data: {
        'username': username,
        'credential': credential,
        'challenge': challenge,
      },
    );

    return result.map((data) {
      final token = AppToken.fromJson(data);
      unawaited(_tokenProvider.saveAppToken(token.token));
      return token;
    });
  }

  Future<AppResult<ChallengeResponse>> startLogin(String username) async {
    final result = await _client.post<Map<String, dynamic>>(
      _loginStartPath,
      data: {'username': username},
    );

    return result.map((data) {
      return ChallengeResponse(
        challenge: data['challenge'] as String,
        userId: null,
      );
    });
  }

  Future<AppResult<AppToken>> completeLogin({
    required String username,
    required Map<String, dynamic> credential,
    required String challenge,
  }) async {
    final result = await _client.post<Map<String, dynamic>>(
      _loginCompletePath,
      data: {
        'username': username,
        'credential': credential,
        'challenge': challenge,
      },
    );

    return result.map((data) {
      final token = AppToken.fromJson(data);
      unawaited(_tokenProvider.saveAppToken(token.token));
      return token;
    });
  }

  Future<AppResult<User>> verifyToken() async {
    final result = await _client.post<Map<String, dynamic>>(
      _verifyPath,
    );

    return result.map((data) {
      return User.fromJson(data['user'] as Map<String, dynamic>);
    });
  }

  Future<void> logout() async {
    await _tokenProvider.clearAppToken();
  }

  Future<bool> isAuthenticated() async {
    return await _tokenProvider.hasAppToken();
  }
}

class ChallengeResponse {
  final String challenge;
  final String? userId;

  const ChallengeResponse({required this.challenge, this.userId});

  factory ChallengeResponse.fromJson(Map<String, dynamic> json) =>
      ChallengeResponse(
        challenge: json['challenge'] as String,
        userId: json['userId'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'challenge': challenge,
        if (userId != null) 'userId': userId,
      };
}
