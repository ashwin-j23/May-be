import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/unified.dart';
import 'biometric_auth.dart';

class TokenVault {
  static const _prefix = 'sb_token_';
  static const _lockKey = 'sb_vault_locked';
  final FlutterSecureStorage _storage;

  TokenVault(this._storage);

  // Provider
  static final tokenVaultProvider = Provider<TokenVault>((ref) {
    return TokenVault(const FlutterSecureStorage());
  });

  Future<void> saveTokens(String platform, TokenSet tokens) async {
    final locked = await _isLocked();
    if (locked) {
      final authenticated = await BiometricAuthService.authenticate(
        localizedReason: 'Authenticate to save credentials',
      );
      if (!authenticated) throw Exception('Biometric authentication required');
    }

    await _storage.write(
      key: '${_prefix}${platform}_access',
      value: tokens.accessToken,
    );

    if (tokens.refreshToken != null) {
      await _storage.write(
        key: '${_prefix}${platform}_refresh',
        value: tokens.refreshToken!,
      );
    }

    await _storage.write(
      key: '${_prefix}${platform}_expires',
      value: tokens.expiresAt.toIso8601String(),
    );
  }

  Future<TokenSet?> getTokens(String platform) async {
    final locked = await _isLocked();
    if (locked) {
      final authenticated = await BiometricAuthService.authenticate(
        localizedReason: 'Authenticate to access credentials',
      );
      if (!authenticated) return null;
    }

    final access = await _storage.read(key: '${_prefix}${platform}_access');
    final refresh = await _storage.read(key: '${_prefix}${platform}_refresh');
    final expiresStr = await _storage.read(key: '${_prefix}${platform}_expires');

    if (access == null || expiresStr == null) return null;

    return TokenSet(
      accessToken: access,
      refreshToken: refresh,
      expiresAt: DateTime.parse(expiresStr),
    );
  }

  Future<void> deleteTokens(String platform) async {
    final locked = await _isLocked();
    if (locked) {
      final authenticated = await BiometricAuthService.authenticate(
        localizedReason: 'Authenticate to remove credentials',
      );
      if (!authenticated) return;
    }
    await _storage.delete(key: '${_prefix}${platform}_access');
    await _storage.delete(key: '${_prefix}${platform}_refresh');
    await _storage.delete(key: '${_prefix}${platform}_expires');
  }

  Future<void> clearAll() async {
    final locked = await _isLocked();
    if (locked) {
      final authenticated = await BiometricAuthService.authenticate(
        localizedReason: 'Authenticate to clear all credentials',
      );
      if (!authenticated) return;
    }
    await _storage.deleteAll();
  }

  Future<void> lockVault() async {
    final authenticated = await BiometricAuthService.authenticate(
      localizedReason: 'Authenticate to lock the credential vault',
    );
    if (authenticated) {
      await _storage.write(key: _lockKey, value: 'true');
    }
  }

  Future<void> unlockVault() async {
    final authenticated = await BiometricAuthService.authenticate(
      localizedReason: 'Authenticate to unlock the credential vault',
    );
    if (authenticated) {
      await _storage.delete(key: _lockKey);
    }
  }

  Future<bool> isVaultLocked() async {
    final locked = await _storage.read(key: _lockKey);
    return locked == 'true';
  }

  Future<bool> _isLocked() async {
    final locked = await _storage.read(key: _lockKey);
    return locked == 'true';
  }
}
