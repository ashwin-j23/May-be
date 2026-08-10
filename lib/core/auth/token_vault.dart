import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../shared/models/unified.dart';

class TokenVault {
  static const _prefix = 'sb_token_';
  final FlutterSecureStorage _storage;

  TokenVault(this._storage);

  Future<void> saveTokens(String platform, TokenSet tokens) async {
    final secure = FlutterSecureStorage(
      aOptions: AndroidOptions(
        encryptedSharedPreferences: true,
      ),
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    );

    await secure.write(
      key: '${_prefix}${platform}_access',
      value: tokens.accessToken,
    );

    if (tokens.refreshToken != null) {
      await secure.write(
        key: '${_prefix}${platform}_refresh',
        value: tokens.refreshToken!,
      );
    }

    await secure.write(
      key: '${_prefix}${platform}_expires',
      value: tokens.expiresAt.toIso8601String(),
    );
  }

  Future<TokenSet?> getTokens(String platform) async {
    final secure = FlutterSecureStorage();
    final access = await secure.read(key: '${_prefix}${platform}_access');
    final refresh = await secure.read(key: '${_prefix}${platform}_refresh');
    final expiresStr = await secure.read(key: '${_prefix}${platform}_expires');

    if (access == null || expiresStr == null) return null;

    return TokenSet(
      accessToken: access,
      refreshToken: refresh,
      expiresAt: DateTime.parse(expiresStr),
    );
  }

  Future<void> deleteTokens(String platform) async {
    final secure = FlutterSecureStorage();
    await secure.delete(key: '${_prefix}${platform}_access');
    await secure.delete(key: '${_prefix}${platform}_refresh');
    await secure.delete(key: '${_prefix}${platform}_expires');
  }

  Future<void> clearAll() async {
    final secure = FlutterSecureStorage();
    await secure.deleteAll();
  }
}