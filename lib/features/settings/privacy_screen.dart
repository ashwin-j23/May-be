import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PrivacyNotifier extends StateNotifier<Map<String, dynamic>> {
  PrivacyNotifier()
      : super({
          'shareListeningActivity': false,
          'showProfilePublicly': false,
          'allowFriendRequests': true,
          'personalizedRecommendations': true,
          'personalizedAds': false,
          'shareCrashReports': true,
          'shareUsageData': true,
          'searchHistoryEnabled': true,
          'listenHistoryEnabled': true,
        });

  void update(String key, dynamic value) {
    state = Map<String, dynamic>.from(state)..[key] = value;
  }
}

final privacyProvider =
    StateNotifierProvider<PrivacyNotifier, Map<String, dynamic>>((ref) {
  return PrivacyNotifier();
});

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(privacyProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Listening Activity'),
                  subtitle:
                      const Text('Let friends see what you are listening to'),
                  leading: const Icon(Icons.public_outlined),
                  trailing: Switch(
                    value: settings['shareListeningActivity'] as bool,
                    onChanged: (v) => ref
                        .read(privacyProvider.notifier)
                        .update('shareListeningActivity', v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Public Profile'),
                  subtitle:
                      const Text('Make your profile discoverable to others'),
                  secondary: const Icon(Icons.person_outline),
                  value: settings['showProfilePublicly'] as bool,
                  onChanged: (v) => ref
                      .read(privacyProvider.notifier)
                      .update('showProfilePublicly', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Allow Friend Requests'),
                  secondary: const Icon(Icons.person_add_outlined),
                  value: settings['allowFriendRequests'] as bool,
                  onChanged: (v) => ref
                      .read(privacyProvider.notifier)
                      .update('allowFriendRequests', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Personalized Recommendations'),
                  subtitle:
                      const Text('Use listening history to suggest music'),
                  secondary: const Icon(Icons.recommend_outlined),
                  value: settings['personalizedRecommendations'] as bool,
                  onChanged: (v) => ref
                      .read(privacyProvider.notifier)
                      .update('personalizedRecommendations', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Personalized Ads'),
                  subtitle: const Text('Allow ads based on your interests'),
                  secondary: const Icon(Icons.ads_click_outlined),
                  value: settings['personalizedAds'] as bool,
                  onChanged: (v) => ref
                      .read(privacyProvider.notifier)
                      .update('personalizedAds', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Search History'),
                  subtitle:
                      const Text('Save search queries to improve results'),
                  secondary: const Icon(Icons.search_outlined),
                  value: settings['searchHistoryEnabled'] as bool,
                  onChanged: (v) => ref
                      .read(privacyProvider.notifier)
                      .update('searchHistoryEnabled', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Listening History'),
                  subtitle: const Text('Track your play history'),
                  secondary: const Icon(Icons.history_outlined),
                  value: settings['listenHistoryEnabled'] as bool,
                  onChanged: (v) => ref
                      .read(privacyProvider.notifier)
                      .update('listenHistoryEnabled', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Share Crash Reports'),
                  subtitle:
                      const Text('Help improve the app by sending crash data'),
                  secondary: const Icon(Icons.bug_report_outlined),
                  value: settings['shareCrashReports'] as bool,
                  onChanged: (v) => ref
                      .read(privacyProvider.notifier)
                      .update('shareCrashReports', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Share Usage Data'),
                  subtitle: const Text('Share anonymous usage analytics'),
                  secondary: const Icon(Icons.analytics_outlined),
                  value: settings['shareUsageData'] as bool,
                  onChanged: (v) => ref
                      .read(privacyProvider.notifier)
                      .update('shareUsageData', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Clear Listening History'),
                  subtitle:
                      const Text('Remove all play history from your account'),
                  trailing: TextButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Clear listening history?'),
                          content: const Text('This action cannot be undone.'),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Cancel')),
                            TextButton(
                              onPressed: () {
                                ref
                                    .read(privacyProvider.notifier)
                                    .update('listenHistoryEnabled', false);
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content:
                                          Text('Listening history cleared')),
                                );
                              },
                              child: const Text('Clear'),
                            ),
                          ],
                        ),
                      );
                    },
                    child: const Text('Clear'),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.download_for_offline_outlined),
                  title: const Text('Clear Downloaded Content'),
                  subtitle: const Text('Remove all offline music'),
                  trailing: TextButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Downloaded content cleared')),
                      );
                    },
                    child: const Text('Clear'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
