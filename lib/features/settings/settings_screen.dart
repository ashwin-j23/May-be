import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/spotify_auth.dart';
import '../../core/auth/token_vault.dart';
import '../../shared/providers/platform_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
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
    final tokenVault = ref.read(tokenVaultProvider);
    final spotifyTokens = await tokenVault.getTokens('spotify');
    final ytmTokens = await tokenVault.getTokens('youtube_music');
    final appleTokens = await tokenVault.getTokens('apple_music');

    setState(() {
      _spotifyConnected = spotifyTokens != null && !spotifyTokens.isExpired;
      _ytmConnected = ytmTokens != null && !ytmTokens.isExpired;
      _appleMusicConnected = appleTokens != null && !appleTokens.isExpired;
      _isLoading = false;
    });
  }

  Future<void> _connectSpotify() async {
    final tokenVault = ref.read(tokenVaultProvider);
    final auth = SpotifyAuthService(tokenVault, const FlutterSecureStorage());
    final result = await auth.authenticate();
    if (result.isSuccess) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Spotify connected successfully')),
        );
      }
      await _checkConnections();
      ref.invalidate(librarySummaryProvider);
      ref.invalidate(playlistsProvider(0));
    } else if (mounted) {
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
    final tokenVault = ref.read(tokenVaultProvider);
    await tokenVault.deleteTokens('spotify');
    await _checkConnections();
    ref.invalidate(librarySummaryProvider);
    ref.invalidate(playlistsProvider(0));
  }

  Future<void> _lockVault() async {
    final vault = ref.read(tokenVaultProvider);
    await vault.lockVault();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Vault locked. Biometric auth required for access.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _SectionHeader(title: 'Account', icon: Icons.person_outline),
                const SizedBox(height: 8),
                _SettingsTile(
                  title: 'Account',
                  subtitle: 'Profile, security, and connected services',
                  icon: Icons.person_outline,
                  onTap: () => context.push('/settings/account'),
                ),
                _SettingsTile(
                  title: 'Connected Services',
                  subtitle: _getConnectedSummary(),
                  icon: Icons.link,
                  onTap: () => context.push('/settings/services'),
                ),
                _SettingsTile(
                  title: 'Biometric Lock',
                  subtitle: 'Require biometrics to access credentials',
                  icon: Icons.fingerprint,
                  trailing: IconButton(
                    icon: const Icon(Icons.lock_outline),
                    onPressed: _lockVault,
                  ),
                  onTap: () => context.push('/settings/account'),
                ),
                const SizedBox(height: 24),
                _SectionHeader(
                    title: 'Playback', icon: Icons.play_circle_outline),
                const SizedBox(height: 8),
                _SettingsTile(
                  title: 'Playback Quality',
                  subtitle:
                      'Streaming quality, buffer, crossfade, and normalization',
                  icon: Icons.tune,
                  onTap: () => context.push('/settings/playback-quality'),
                ),
                _SettingsTile(
                  title: 'Downloads',
                  subtitle: 'Offline music management',
                  icon: Icons.download_for_offline_outlined,
                  onTap: () {},
                ),
                const SizedBox(height: 24),
                _SectionHeader(
                    title: 'Notifications', icon: Icons.notifications_outlined),
                const SizedBox(height: 8),
                _SettingsTile(
                  title: 'Notifications',
                  subtitle: 'Push, email, and in-app alerts',
                  icon: Icons.notifications_outlined,
                  onTap: () => context.push('/settings/notifications'),
                ),
                const SizedBox(height: 24),
                _SectionHeader(
                    title: 'Privacy & Security', icon: Icons.shield_outlined),
                const SizedBox(height: 8),
                _SettingsTile(
                  title: 'Privacy',
                  subtitle: 'Data sharing, history, and personalization',
                  icon: Icons.shield_outlined,
                  onTap: () => context.push('/settings/privacy'),
                ),
                const SizedBox(height: 24),
                _SectionHeader(title: 'About', icon: Icons.info_outline),
                const SizedBox(height: 8),
                _SettingsTile(
                  title: 'About SoundBridge',
                  subtitle: 'Version, licenses, and legal',
                  icon: Icons.info_outline,
                  onTap: () => context.push('/settings/about'),
                ),
                const SizedBox(height: 32),
              ],
            ),
    );
  }

  String _getConnectedSummary() {
    final services = <String>[];
    if (_spotifyConnected) services.add('Spotify');
    if (_ytmConnected) services.add('YouTube Music');
    if (_appleMusicConnected) services.add('Apple Music');
    if (services.isEmpty) return 'No services connected';
    return '${services.join(', ')} connected';
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.primary,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? trailing;

  const _SettingsTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: trailing ?? const Icon(Icons.chevron_right, size: 20),
        onTap: onTap,
      ),
    );
  }
}
