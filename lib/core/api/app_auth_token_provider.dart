import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:soundbridge/shared/utils/logger.dart';

class AppAuthTokenProvider implements AuthTokenProvider {
  static const _storageKey = 'sb_app_token';
  final FlutterSecureStorage _storage;

  AppAuthTokenProvider(this._storage);

  @override
  Future<String?> getAppToken() async {
    try {
      return await _storage.read(key: _storageKey);
    } catch (e, stackTrace) {
      AuthLogger.e('Failed to read app token', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  @override
  Future<void> clearAppToken() async {
    try {
      await _storage.delete(key: _storageKey);
    } catch (e, stackTrace) {
      AuthLogger.e('Failed to clear app token', error: e, stackTrace: stackTrace);
    }
  }

  Future<void> saveAppToken(String token) async {
    try {
      await _storage.write(key: _storageKey, value: token);
    } catch (e, stackTrace) {
      AuthLogger.e('Failed to save app token', error: e, stackTrace: stackTrace);
    }
  }

  Future<bool> hasAppToken() async {
    final token = await getAppToken();
    return token != null && token.isNotEmpty;
  }
}
