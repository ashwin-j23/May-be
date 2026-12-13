import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/auth/spotify_auth.dart';
import '../../core/auth/youtube_music_auth.dart';
import '../../core/auth/apple_music_auth.dart';
import '../../core/auth/token_vault.dart';
import '../../shared/constants/app_config.dart';
import '../../shared/models/unified.dart';
import 'apple_music_auth_screen.dart';

class ConnectedServicesScreen extends ConsumerStatefulWidget {
  const ConnectedServicesScreen({super.key});

  @override
  ConsumerState<ConnectedServicesScreen> createState() =>
      _ConnectedServicesScreenState();
}

class _ConnectedServicesScreenState
    extends ConsumerState<ConnectedServicesScreen> {
  bool _spotifyConnected = false;
  bool _ytmConnected = false;
  bool _appleMusicConnected = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkConnections();
  }

  Future<void> _checkConnections() async {
    final vault = ref.read(tokenVaultProvider);
    final spotifyTokens = await vault.getTokens('spotify');
    final ytmTokens = await vault.getTokens('youtube_music');
    final appleTokens = await vault.getTokens('apple_music');

    setState(() {
      _spotifyConnected = spotifyTokens != null && !spotifyTokens.isExpired;
      _ytmConnected = ytmTokens != null && !ytmTokens.isExpired;
      _appleMusicConnected = appleTokens != null && !appleTokens.isExpired;
      _isLoading = false;
    });
  }

  Future<void> _connectSpotify() async {
    final vault = ref.read(tokenVaultProvider);
    final auth = SpotifyAuthService(vault, const FlutterSecureStorage());
    final result = await auth.authenticate();
    if (result.isSuccess && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Spotify connected successfully')),
      );
      await _checkConnections();
    } else if (result.isFailure && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to connect: ${result.error}')),
      );
    }
  }

  Future<void> _disconnectSpotify() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Disconnect Spotify?'),
        content: const Text(
            'You will lose access to Spotify playlists and library until you reconnect.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Disconnect')),
        ],
      ),
    );
    if (confirmed != true) return;
    final vault = ref.read(tokenVaultProvider);
    await vault.deleteTokens('spotify');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Spotify disconnected')),
      );
      await _checkConnections();
    }
  }

  Future<void> _connectYTM() async {
    final vault = ref.read(tokenVaultProvider);
    final auth = YouTubeMusicAuthService(vault, const FlutterSecureStorage());
    final result = await auth.authenticate();
    if (result.isSuccess && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('YouTube Music connected successfully')),
      );
      await _checkConnections();
    } else if (result.isFailure && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to connect: ${result.error}')),
      );
    }
  }

  Future<void> _disconnectYTM() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Disconnect YouTube Music?'),
        content: const Text(
            'You will lose access to YouTube Music playlists and library until you reconnect.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Disconnect')),
        ],
      ),
    );
    if (confirmed != true) return;
    final vault = ref.read(tokenVaultProvider);
    await vault.deleteTokens('youtube_music');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('YouTube Music disconnected')),
      );
      await _checkConnections();
    }
  }

  Future<void> _connectAppleMusic() async {
    final userToken = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AppleMusicAuthScreen(
          developerToken: AppConfig.current.appleDeveloperToken,
        ),
      ),
    );

    if (userToken == null || !mounted) return;

    final vault = ref.read(tokenVaultProvider);
    final auth = AppleMusicAuthService(vault, const FlutterSecureStorage());
    final result = await auth.authenticate(userToken as String);
    if (result.isSuccess && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Apple Music connected successfully')),
      );
      await _checkConnections();
    } else if (result.isFailure && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to connect: ${result.error}')),
      );
    }
  }

  Future<void> _disconnectAppleMusic() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Disconnect Apple Music?'),
        content: const Text(
            'You will lose access to Apple Music playlists and library until you reconnect.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Disconnect')),
        ],
      ),
    );
    if (confirmed != true) return;
    final vault = ref.read(tokenVaultProvider);
    await vault.deleteTokens('apple_music');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Apple Music disconnected')),
      );
      await _checkConnections();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Connected Services')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _ServiceTile(
                  platform: Platform.spotify,
                  name: 'Spotify',
                  icon: Icons.music_note,
                  color: const Color(0xFF1DB954),
                  isConnected: _spotifyConnected,
                  onConnect: _connectSpotify,
                  onDisconnect: _disconnectSpotify,
                ),
                const SizedBox(height: 12),
                _ServiceTile(
                  platform: Platform.youtubeMusic,
                  name: 'YouTube Music',
                  icon: Icons.play_circle,
                  color: const Color(0xFFFF0000),
                  isConnected: _ytmConnected,
                  onConnect: _connectYTM,
                  onDisconnect: _disconnectYTM,
                ),
                const SizedBox(height: 12),
                _ServiceTile(
                  platform: Platform.appleMusic,
                  name: 'Apple Music',
                  icon: Icons.apple,
                  color: const Color(0xFFFA233B),
                  isConnected: _appleMusicConnected,
                  onConnect: _connectAppleMusic,
                  onDisconnect: _disconnectAppleMusic,
                ),
                const SizedBox(height: 32),
                Text(
                  'Data Access',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: const Text('Library Sync'),
                        subtitle:
                            const Text('Keep playlists and tracks in sync'),
                        trailing: Switch(value: true, onChanged: (_) {}),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        title: const Text('Play History'),
                        subtitle: const Text(
                            'Share listening history across services'),
                        trailing: Switch(value: true, onChanged: (_) {}),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        title: const Text('Auto-connect on Launch'),
                        subtitle: const Text(
                            'Reconnect services when the app starts'),
                        trailing: Switch(value: true, onChanged: (_) {}),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  final Platform platform;
  final String name;
  final IconData icon;
  final Color color;
  final bool isConnected;
  final VoidCallback onConnect;
  final VoidCallback onDisconnect;

  const _ServiceTile({
    required this.platform,
    required this.name,
    required this.icon,
    required this.color,
    required this.isConnected,
    required this.onConnect,
    required this.onDisconnect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(isConnected ? 'Connected' : 'Not connected'),
        trailing: isConnected
            ? TextButton(
                onPressed: onDisconnect, child: const Text('Disconnect'))
            : ElevatedButton(
                onPressed: onConnect,
                style: ElevatedButton.styleFrom(
                    backgroundColor: color, foregroundColor: Colors.white),
                child: const Text('Connect'),
              ),
      ),
    );
  }
}
