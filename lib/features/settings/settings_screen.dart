import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/spotify_auth.dart';
import '../../core/auth/token_vault.dart';
import '../../core/theme/adaptive_theme_provider.dart';
import '../../shared/providers/platform_providers.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/maybe_colors.dart';
import '../../shared/widgets/maybe_widgets.dart';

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
    try {
      final spotifyTokens = await tokenVault.getTokens('spotify');
      final ytmTokens = await tokenVault.getTokens('youtube_music');
      final appleTokens = await tokenVault.getTokens('apple_music');
      _spotifyConnected = spotifyTokens != null && !spotifyTokens.isExpired;
      _ytmConnected = ytmTokens != null && !ytmTokens.isExpired;
      _appleMusicConnected = appleTokens != null && !appleTokens.isExpired;
    } catch (_) {
      // A locked or unreadable vault shows as "not connected" rather than
      // leaving the settings page stuck on a spinner.
    }
    if (mounted) setState(() => _isLoading = false);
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
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(0, 0, 0, 32),
                children: [
                  const ScreenHeader(title: 'Settings'),
                  const _SectionLabel('Appearance'),
                  const _AppearanceCard(),
                  const _SectionLabel('Account'),
                  _SettingsGroup(children: [
                    _SettingsTile(
                      title: 'Account',
                      subtitle: 'Profile, security and connected services',
                      icon: Icons.person_outline_rounded,
                      onTap: () => context.push('/settings/account'),
                    ),
                    _SettingsTile(
                      title: 'Connected services',
                      subtitle: _getConnectedSummary(),
                      icon: Icons.link_rounded,
                      onTap: () => context.push('/settings/services'),
                    ),
                    _SettingsTile(
                      title: 'Biometric lock',
                      subtitle: 'Require biometrics to open your credentials',
                      icon: Icons.fingerprint_rounded,
                      trailing: IconButton(
                        tooltip: 'Lock now',
                        icon: const Icon(Icons.lock_outline_rounded),
                        onPressed: _lockVault,
                      ),
                      onTap: () => context.push('/settings/account'),
                    ),
                  ]),
                  const _SectionLabel('Playback'),
                  _SettingsGroup(children: [
                    _SettingsTile(
                      title: 'Playback quality',
                      subtitle:
                          'Streaming quality, buffer, crossfade and normalization',
                      icon: Icons.graphic_eq_rounded,
                      onTap: () => context.push('/settings/playback-quality'),
                    ),
                    _SettingsTile(
                      title: 'Downloads',
                      subtitle: 'Offline music and storage',
                      icon: Icons.download_for_offline_outlined,
                      onTap: () {},
                    ),
                  ]),
                  const _SectionLabel('Notifications and privacy'),
                  _SettingsGroup(children: [
                    _SettingsTile(
                      title: 'Notifications',
                      subtitle: 'Push, email and in-app alerts',
                      icon: Icons.notifications_none_rounded,
                      onTap: () => context.push('/settings/notifications'),
                    ),
                    _SettingsTile(
                      title: 'Privacy',
                      subtitle: 'Data sharing, history and personalization',
                      icon: Icons.shield_outlined,
                      onTap: () => context.push('/settings/privacy'),
                    ),
                  ]),
                  const _SectionLabel('About'),
                  _SettingsGroup(children: [
                    _SettingsTile(
                      title: 'About May~be',
                      subtitle: 'Version, licenses and legal',
                      icon: Icons.info_outline_rounded,
                      onTap: () => context.push('/settings/about'),
                    ),
                  ]),
                ],
              ),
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

/// Small mono label above each settings group.
class _SectionLabel extends StatelessWidget {
  final String title;
  const _SectionLabel(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
      child: Text(title.toUpperCase(), style: MaybeText.eyebrow),
    );
  }
}

/// Rounded card holding a run of tiles separated by hairlines.
class _SettingsGroup extends StatelessWidget {
  final List<Widget> children;
  const _SettingsGroup({required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(indent: 60),
              children[i],
            ],
          ],
        ),
      ),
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
    return ListTile(
      minTileHeight: 60,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: Icon(icon, color: MaybeColors.paperDim),
      title: Text(title, style: Theme.of(context).textTheme.titleMedium),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      trailing: trailing ??
          const Icon(Icons.chevron_right_rounded,
              size: 20, color: MaybeColors.faint),
      onTap: onTap,
    );
  }
}

/// Adaptive Theming controls: how far the album art may recolour the app,
/// plus a live preview of the colours taken from what is playing.
class _AppearanceCard extends ConsumerWidget {
  const _AppearanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(adaptiveThemeProvider);
    final tones = engine.tones;
    final level = engine.level;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Adaptive colours', style: textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(level.description, style: textTheme.bodySmall),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<AdaptiveLevel>(
                  showSelectedIcon: false,
                  segments: [
                    for (final l in AdaptiveLevel.values)
                      ButtonSegment(value: l, label: Text(l.label)),
                  ],
                  selected: {level},
                  onSelectionChanged: (s) =>
                      ref.read(adaptiveThemeProvider).setLevel(s.first),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (final (label, color) in [
                    ('Accent', tones.accent),
                    ('Second', tones.secondary),
                    ('Glow', tones.glow),
                    ('Ground', tones.ground),
                    ('Surface', tones.surface),
                  ])
                    Expanded(
                      child: Semantics(
                        label: '$label colour',
                        child: Column(
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 800),
                              curve: Curves.easeInOutCubic,
                              height: 32,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: MaybeColors.hairline),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(label, style: MaybeText.meta),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Mood: ${engine.currentMood.name}',
                style: MaybeText.meta.copyWith(color: MaybeColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
