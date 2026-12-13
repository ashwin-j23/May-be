import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../shared/models/unified.dart';
import '../../shared/models/token_set.dart';
import '../auth/token_vault.dart';
import '../auth/spotify_auth.dart';
import '../auth/auth_result.dart';

abstract class PlatformConnectorService {
  Platform get platform;
  String get displayName;
  IconData get icon;
  Color get brandColor;

  Future<bool> isConnected();
  Future<AuthResult> connect();
  Future<void> disconnect();
  Future<ConnectionStatus> getStatus();
  Future<void> syncLibrary();
}

class ConnectionStatus {
  final bool isConnected;
  final DateTime? connectedAt;
  final DateTime? lastSyncAt;
  final int? libraryCount;
  final String? error;

  const ConnectionStatus({
    required this.isConnected,
    this.connectedAt,
    this.lastSyncAt,
    this.libraryCount,
    this.error,
  });

  ConnectionStatus copyWith({
    bool? isConnected,
    DateTime? connectedAt,
    DateTime? lastSyncAt,
    int? libraryCount,
    String? error,
  }) {
    return ConnectionStatus(
      isConnected: isConnected ?? this.isConnected,
      connectedAt: connectedAt ?? this.connectedAt,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      libraryCount: libraryCount ?? this.libraryCount,
      error: error ?? this.error,
    );
  }
}

class SpotifyConnector implements PlatformConnectorService {
  @override
  Platform get platform => Platform.spotify;

  @override
  String get displayName => 'Spotify';

  @override
  IconData get icon => Icons.music_note;

  @override
  Color get brandColor => const Color(0xFF1DB954);

  final TokenVault _vault;
  final FlutterSecureStorage _storage;

  SpotifyConnector(this._vault, this._storage);

  @override
  Future<bool> isConnected() async {
    final tokens = await _vault.getTokens('spotify');
    return tokens != null && !tokens.isExpired;
  }

  @override
  Future<AuthResult> connect() async {
    final auth = SpotifyAuthService(_vault, _storage);
    final result = await auth.authenticate();
    if (result.isSuccess) {
      return AuthResult.success(result.tokens!);
    } else if (result.isFailure) {
      return AuthResult.failure(result.error!);
    }
    return AuthResult.failure('Unknown error');
  }

  @override
  Future<void> disconnect() async {
    await _vault.deleteTokens('spotify');
  }

  @override
  Future<ConnectionStatus> getStatus() async {
    final tokens = await _vault.getTokens('spotify');
    return ConnectionStatus(
      isConnected: tokens != null && !tokens.isExpired,
      connectedAt: tokens != null
          ? DateTime.now().subtract(const Duration(days: 1))
          : null,
    );
  }

  @override
  Future<void> syncLibrary() async {
    // Library sync is handled by adapters on demand
  }
}
