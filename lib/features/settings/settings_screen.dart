import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/spotify_auth.dart';
import '../../core/auth/token_vault.dart';
import '../../core/platform/platform_adapter_factory.dart';
import '../../core/storage/download_manager.dart';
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
  String _downloadQuality = 'high';
  String _storageUsed = '0 MB / 10 GB';

  @override
  void initState() {
    super.initState();
    _checkConnections();
    _updateStorageInfo();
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
    });
  }

  Future<void> _updateStorageInfo() async {
    // In a real implementation, calculate actual storage
    setState(() {
      _storageUsed = '2.4 GB / 10 GB';
    });
  }

  Future<void> _connectSpotify() async {
    final tokenVault = ref.read(tokenVaultProvider);
    final auth = SpotifyAuthService(tokenVault, const FlutterSecureStorage());
    
    final tokens = await auth.authenticate();
    if (tokens != null) {
      await _checkConnections();
      ref.invalidate(librarySummaryProvider);
      ref.invalidate(playlistsProvider(0));
    }
  }

  Future<void> _disconnectSpotify() async {
    final tokenVault = ref.read(tokenVaultProvider);
    await tokenVault.deleteTokens('spotify');
    await _checkConnections();
    ref.invalidate(librarySummaryProvider);
    ref.invalidate(playlistsProvider(0));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Connected Services
          Text(
            'Connected Services',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          
          _ServiceCard(
            name: 'Spotify',
            icon: Icons.music_note,
            color: const Color(0xFF1DB954),
            isConnected: _spotifyConnected,
            onConnect: _connectSpotify,
            onDisconnect: _disconnectSpotify,
          ),
          
          _ServiceCard(
            name: 'YouTube Music',
            icon: Icons.play_circle,
            color: const Color(0xFFFF0000),
            isConnected: _ytmConnected,
            onConnect: () {}, // TODO: Implement YTM auth
            onDisconnect: () {}, // TODO: Implement YTM logout
          ),
          
          _ServiceCard(
            name: 'Apple Music',
            icon: Icons.music_note,
            color: const Color(0xFFFA233B),
            isConnected: _appleMusicConnected,
            onConnect: () {}, // TODO: Implement Apple Music auth
            onDisconnect: () {}, // TODO: Implement Apple Music logout
          ),

          const SizedBox(height: 32),

          // Playback Quality
          Text(
            'Playback Quality',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Streaming Quality'),
                  subtitle: const Text('Quality when on mobile data'),
                  trailing: DropdownButton<String>(
                    value: _downloadQuality,
                    items: const [
                      DropdownMenuItem(value: 'lossless', child: Text('Lossless')),
                      DropdownMenuItem(value: 'veryHigh', child: Text('Very High (320kbps)')),
                      DropdownMenuItem(value: 'high', child: Text('High (256kbps)')),
                      DropdownMenuItem(value: 'medium', child: Text('Medium (128kbps)')),
                    ],
                    onChanged: (value) {
                      setState(() => _downloadQuality = value!);
                    },
                  ),
                ),
                ListTile(
                  title: const Text('Download Quality'),
                  subtitle: const Text('Quality for offline downloads'),
                  trailing: DropdownButton<String>(
                    value: _downloadQuality,
                    items: const [
                      DropdownMenuItem(value: 'lossless', child: Text('Lossless')),
                      DropdownMenuItem(value: 'veryHigh', child: Text('Very High (320kbps)')),
                      DropdownMenuItem(value: 'high', child: Text('High (256kbps)')),
                    ],
                    onChanged: (value) {
                      setState(() => _downloadQuality = value!);
                    },
                  ),
                ),
                ListTile(
                  title: const Text('Gapless Playback'),
                  subtitle: const Text('Seamless transitions between tracks'),
                  trailing: Switch(
                    value: true,
                    onChanged: (value) {},
                  ),
                ),
                ListTile(
                  title: const Text('Crossfade'),
                  subtitle: const Text('2 second crossfade between tracks'),
                  trailing: Switch(
                    value: true,
                    onChanged: (value) {},
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Storage
          Text(
            'Storage',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Used Space'),
                  subtitle: Text(_storageUsed),
                  trailing: const Icon(Icons.storage),
                ),
                ListTile(
                  title: const Text('Clear Cache'),
                  subtitle: const Text('Remove temporary files'),
                  trailing: TextButton(
                    onPressed: () {},
                    child: const Text('Clear'),
                  ),
                ),
                ListTile(
                  title: const Text('Manage Downloads'),
                  subtitle: const Text('View and delete offline content'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    // Navigate to downloads management
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Appearance
          Text(
            'Appearance',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Theme'),
                  subtitle: const Text('Adaptive theming based on album art'),
                  trailing: Switch(
                    value: true,
                    onChanged: (value) {},
                  ),
                ),
                ListTile(
                  title: const Text('Visualizer'),
                  subtitle: const Text('Show audio visualizer on now playing'),
                  trailing: Switch(
                    value: true,
                    onChanged: (value) {},
                  ),
                ),
                ListTile(
                  title: const Text('Animations'),
                  subtitle: const Text('Smooth transitions and effects'),
                  trailing: Switch(
                    value: true,
                    onChanged: (value) {},
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Support
          Text(
            'Support SoundBridge',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.favorite, color: Colors.red),
                  title: const Text('Become a Supporter'),
                  subtitle: const Text('\$3/month - Exclusive themes, 50GB storage, beta access'),
                  trailing: TextButton(
                    onPressed: () {},
                    child: const Text('Support'),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.star, color: Colors.amber),
                  title: const Text('Become a Patron'),
                  subtitle: const Text('\$10/month - Unlimited storage, custom themes, credits'),
                  trailing: TextButton(
                    onPressed: () {},
                    child: const Text('Support'),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.code, color: Colors.blue),
                  title: const Text('GitHub Sponsors'),
                  subtitle: const Text('One-time or monthly donation'),
                  trailing: TextButton(
                    onPressed: () {},
                    child: const Text('Donate'),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // About
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Version'),
                  trailing: const Text('1.0.0'),
                ),
                ListTile(
                  title: const Text('Open Source License'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {},
                ),
                ListTile(
                  title: const Text('Privacy Policy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {},
                ),
                ListTile(
                  title: const Text('Report an Issue'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {},
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  final String name;
  final IconData icon;
  final Color color;
  final bool isConnected;
  final VoidCallback onConnect;
  final VoidCallback onDisconnect;

  const _ServiceCard({
    required this.name,
    required this.icon,
    required this.color,
    required this.isConnected,
    required this.onConnect,
    required this.onDisconnect,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.2),
          child: Icon(icon, color: color),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(isConnected ? 'Connected' : 'Not connected'),
        trailing: isConnected
            ? TextButton(
                onPressed: onDisconnect,
                child: const Text('Disconnect'),
              )
            : ElevatedButton(
                onPressed: onConnect,
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Connect'),
              ),
      ),
    );
  }
}