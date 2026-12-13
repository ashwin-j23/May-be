import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class BiometricAuthService {
  static const _storageKey = 'sb_biometric_enabled';
  static final LocalAuthentication _auth = LocalAuthentication();

  static Future<bool> isBiometricAvailable() async {
    try {
      return await _auth.canCheckBiometrics && await _auth.isDeviceSupported();
    } on PlatformException {
      return false;
    }
  }

  static Future<BiometricType?> getAvailableBiometric() async {
    try {
      final types = await _auth.getAvailableBiometrics();
      if (types.contains(BiometricType.fingerprint))
        return BiometricType.fingerprint;
      if (types.contains(BiometricType.face)) return BiometricType.face;
      if (types.contains(BiometricType.strong)) return BiometricType.strong;
      return types.isNotEmpty ? types.first : null;
    } on PlatformException {
      return null;
    }
  }

  static Future<bool> authenticate({
    String? localizedReason,
    bool? stickyAuth = true,
  }) async {
    try {
      if (!await isBiometricAvailable()) return false;

      final biometric = await getAvailableBiometric();
      final reason = localizedReason ??
          'Authenticate with ${biometric == BiometricType.fingerprint ? 'fingerprint' : biometric == BiometricType.face ? 'Face ID' : 'biometrics'} to continue';

      return await _auth.authenticate(
        localizedReason: reason,
        options: AuthenticationOptions(
          stickyAuth: stickyAuth ?? true,
          biometricOnly: true,
        ),
      );
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isBiometricEnabled(FlutterSecureStorage storage) async {
    try {
      final value = await storage.read(key: _storageKey);
      return value == 'true';
    } catch (_) {
      return false;
    }
  }

  static Future<void> setBiometricEnabled(
      FlutterSecureStorage storage, bool enabled) async {
    if (enabled) {
      final authenticated = await authenticate(
        localizedReason: 'Confirm your identity to enable biometric lock',
      );
      if (!authenticated) throw Exception('Biometric authentication failed');
    }
    await storage.write(key: _storageKey, value: enabled.toString());
  }
}
