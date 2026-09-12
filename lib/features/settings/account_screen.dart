import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/auth/spotify_auth.dart';
import '../../core/auth/token_vault.dart';
import '../../core/auth/biometric_auth.dart';
import '../../shared/constants/app_config.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _biometricEnabled = false;
  bool _isLoading = false;
  String? _displayName;

  @override
  void initState() {
    super.initState();
    _loadAccountState();
  }

  Future<void> _loadAccountState() async {
    final vault = ref.read(tokenVaultProvider);
    final storage = const FlutterSecureStorage();
    final biometric = await BiometricAuthService.isBiometricEnabled(storage);
    final tokens = await vault.getTokens('spotify');
    setState(() {
      _biometricEnabled = biometric;
      _displayName = tokens != null ? 'SoundBridge User' : null;
    });
  }

  Future<void> _toggleBiometric() async {
    final vault = ref.read(tokenVaultProvider);
    final storage = const FlutterSecureStorage();
    setState(() => _isLoading = true);

    final available = await BiometricAuthService.isBiometricAvailable();
    if (!available) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Biometric authentication is not available on this device')),
        );
      }
      return;
    }

    final authenticated = await BiometricAuthService.authenticate(
      localizedReason: 'Confirm to change biometric lock setting',
    );

    setState(() => _isLoading = false);

    if (authenticated) {
      final newValue = !_biometricEnabled;
      await BiometricAuthService.setBiometricEnabled(storage, newValue);
      setState(() => _biometricEnabled = newValue);
    }
  }

  Future<void> _connectSpotify() async {
    setState(() => _isLoading = true);
    final vault = ref.read(tokenVaultProvider);
    final auth = SpotifyAuthService(vault, const FlutterSecureStorage());
    final result = await auth.authenticate();
    setState(() => _isLoading = false);
    if (result.isSuccess && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Spotify connected successfully')),
      );
      await _loadAccountState();
    } else if (result.isFailure && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to connect: ${result.error}')),
      );
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Disconnect Spotify?'),
        content: const Text(
            'You will need to re-authenticate to access Spotify features.'),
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
    final auth = SpotifyAuthService(vault, const FlutterSecureStorage());
    await auth.logout();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Disconnected from Spotify')),
      );
      await _loadAccountState();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 48,
                          backgroundColor: theme.colorScheme.primaryContainer,
                          child: Icon(Icons.person,
                              size: 48,
                              color: theme.colorScheme.onPrimaryContainer),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _displayName ?? 'Guest User',
                          style: theme.textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'SoundBridge Account',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Security',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  title: const Text('Biometric Lock'),
                  subtitle: const Text(
                      'Require biometric authentication to open the app'),
                  secondary: const Icon(Icons.fingerprint),
                  value: _biometricEnabled,
                  onChanged: _isLoading ? null : (_) => _toggleBiometric(),
                ),
                const SizedBox(height: 24),
                Text(
                  'Connected Services',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1DB954).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child:
                        const Icon(Icons.music_note, color: Color(0xFF1DB954)),
                  ),
                  title: const Text('Spotify'),
                  subtitle: Text(
                      _displayName != null ? 'Connected' : 'Not connected'),
                  trailing: _displayName != null
                      ? TextButton(
                          onPressed: _logout, child: const Text('Disconnect'))
                      : ElevatedButton(
                          onPressed: _isLoading ? null : _connectSpotify,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1DB954),
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Connect'),
                        ),
                ),
                const SizedBox(height: 24),
                Text(
                  'App Information',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('Version'),
                  subtitle: Text(AppConfig.current.appName),
                  trailing: Text(
                    '1.0.0',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: const Text('Terms of Service'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/settings/about?tab=terms'),
                ),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy Policy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/settings/about?tab=privacy'),
                ),
              ],
            ),
    );
  }
}
