import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AboutScreen extends StatefulWidget {
  final String? initialTab;

  const AboutScreen({super.key, this.initialTab});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  String _version = '1.0.0';
  String _buildNumber = '1';

  @override
  void initState() {
    super.initState();
    _loadAppInfo();
  }

  Future<void> _loadAppInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      setState(() {
        _version = info.version;
        _buildNumber = info.buildNumber;
      });
    } catch (_) {
      _version = '1.0.0';
      _buildNumber = '1';
    }
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTerms = widget.initialTab == 'terms';
    final isPrivacy = widget.initialTab == 'privacy';

    Widget body;
    if (isTerms) {
      body = _buildTermsBody(theme);
    } else if (isPrivacy) {
      body = _buildPrivacyBody(theme);
    } else {
      body = _buildDefaultBody(theme);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isTerms
            ? 'Terms of Service'
            : isPrivacy
                ? 'Privacy Policy'
                : 'About'),
      ),
      body: body,
    );
  }

  Widget _buildDefaultBody(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 32),
        Center(
          child: Column(
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Icon(Icons.music_note,
                    size: 56, color: theme.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(height: 24),
              Text(
                'SoundBridge',
                style: theme.textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Version $_version ($_buildNumber)',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 40),
        Card(
          child: Column(
            children: [
              _AboutTile(
                icon: Icons.description_outlined,
                title: 'Terms of Service',
                onTap: () => context.push('/settings/about?tab=terms'),
              ),
              const Divider(height: 1),
              _AboutTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy Policy',
                onTap: () => context.push('/settings/about?tab=privacy'),
              ),
              const Divider(height: 1),
              _AboutTile(
                icon: Icons.code_outlined,
                title: 'Open Source Licenses',
                onTap: () => _showLicensesDialog(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              _AboutTile(
                icon: Icons.feedback_outlined,
                title: 'Send Feedback',
                onTap: () => _launchUrl(
                    'mailto:feedback@maybe.app?subject=May~be Feedback'),
              ),
              const Divider(height: 1),
              _AboutTile(
                icon: Icons.bug_report_outlined,
                title: 'Report an Issue',
                onTap: () =>
                    _launchUrl('https://github.com/ashwin-j23/May~be/issues'),
              ),
              const Divider(height: 1),
              _AboutTile(
                icon: Icons.share_outlined,
                title: 'Share the App',
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Share link copied to clipboard')),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            'Made with love by the SoundBridge team',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(
            '2026 SoundBridge. All rights reserved.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTermsBody(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Terms of Service',
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Text(
          'Last updated: August 2026',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          _termsText,
          style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
        ),
      ],
    );
  }

  Widget _buildPrivacyBody(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Privacy Policy',
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Text(
          'Last updated: August 2026',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          _privacyText,
          style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
        ),
      ],
    );
  }

  void _showLicensesDialog(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'SoundBridge',
      applicationVersion: '$_version ($_buildNumber)',
      applicationIcon: Icon(Icons.music_note,
          size: 48, color: Theme.of(context).colorScheme.primary),
    );
  }

  static const _termsText = '''
SoundBridge Terms of Service

1. Acceptance of Terms
By using SoundBridge, you agree to these Terms of Service. If you do not agree, please do not use the app.

2. Description of Service
SoundBridge is a unified music aggregator that connects to third-party music streaming services. We do not host or distribute copyrighted music.

3. User Accounts
You are responsible for maintaining the confidentiality of your account credentials. You agree to notify us immediately of any unauthorized use.

4. Third-Party Services
SoundBridge integrates with Spotify, YouTube Music, and Apple Music. Your use of these services is subject to their respective terms and conditions.

5. Intellectual Property
All content accessed through SoundBridge is owned by the respective content providers. We do not claim ownership over third-party content.

6. Limitation of Liability
SoundBridge is provided "as is" without warranty. We are not liable for any damages arising from your use of the app.

7. Changes to Terms
We may update these terms at any time. Continued use of SoundBridge after changes constitutes acceptance of the new terms.
  ''';

  static const _privacyText = '''
SoundBridge Privacy Policy

1. Information We Collect
We collect minimal information necessary to provide the app. This includes authentication tokens (stored securely on your device), listening preferences, and app usage statistics.

2. How We Use Information
We use collected data solely to improve your experience with SoundBridge. We do not sell or share your personal data with third parties.

3. Data Storage
Your authentication tokens are stored securely using platform-native secure storage (Keychain on iOS, Encrypted SharedPreferences on Android).

4. Third-Party Services
SoundBridge connects to Spotify, YouTube Music, and Apple Music APIs. Your interactions with these services are governed by their respective privacy policies.

5. Data Retention
You can delete your data at any time by disconnecting services or uninstalling the app. We do not retain personal data after account disconnection.

6. Children's Privacy
SoundBridge is not intended for children under 13. We do not knowingly collect data from children.

7. Contact Us
If you have questions about this privacy policy, please contact us at privacy@maybe.app.
  ''';
}

class _AboutTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _AboutTile(
      {required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
