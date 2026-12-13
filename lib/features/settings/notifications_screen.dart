import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class NotificationsNotifier extends StateNotifier<Map<String, dynamic>> {
  NotificationsNotifier()
      : super({
          'newReleaseAlerts': true,
          'playlistUpdates': true,
          'friendActivity': false,
          'weeklyDigest': true,
          'pushEnabled': true,
          'emailEnabled': false,
          'inAppEnabled': true,
          'soundEnabled': true,
          'vibrationEnabled': true,
        });

  void update(String key, dynamic value) {
    state = Map<String, dynamic>.from(state)..[key] = value;
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, Map<String, dynamic>>((ref) {
  return NotificationsNotifier();
});

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Push Notifications'),
                  subtitle: const Text('Receive notifications on this device'),
                  leading: const Icon(Icons.notifications_active_outlined),
                  trailing: Switch(
                    value: settings['pushEnabled'] as bool,
                    onChanged: (v) => ref
                        .read(notificationsProvider.notifier)
                        .update('pushEnabled', v),
                  ),
                ),
                if (settings['pushEnabled'] as bool) ...[
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('New Releases'),
                    subtitle: const Text(
                        'Get notified when artists you follow release new music'),
                    secondary: const Icon(Icons.album_outlined),
                    value: settings['newReleaseAlerts'] as bool,
                    onChanged: (v) => ref
                        .read(notificationsProvider.notifier)
                        .update('newReleaseAlerts', v),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Playlist Updates'),
                    subtitle: const Text('When followed playlists are updated'),
                    secondary: const Icon(Icons.playlist_play_outlined),
                    value: settings['playlistUpdates'] as bool,
                    onChanged: (v) => ref
                        .read(notificationsProvider.notifier)
                        .update('playlistUpdates', v),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Friend Activity'),
                    subtitle:
                        const Text('When friends share music or playlists'),
                    secondary: const Icon(Icons.people_outline),
                    value: settings['friendActivity'] as bool,
                    onChanged: (v) => ref
                        .read(notificationsProvider.notifier)
                        .update('friendActivity', v),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Email Notifications'),
                  subtitle: const Text('Receive updates via email'),
                  secondary: const Icon(Icons.email_outlined),
                  value: settings['emailEnabled'] as bool,
                  onChanged: (v) => ref
                      .read(notificationsProvider.notifier)
                      .update('emailEnabled', v),
                ),
                if (settings['emailEnabled'] as bool) ...[
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Weekly Digest'),
                    subtitle:
                        const Text('Weekly summary of your listening activity'),
                    secondary: const Icon(Icons.calendar_today_outlined),
                    value: settings['weeklyDigest'] as bool,
                    onChanged: (v) => ref
                        .read(notificationsProvider.notifier)
                        .update('weeklyDigest', v),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('In-App Notifications'),
                  subtitle:
                      const Text('Show notification banners inside the app'),
                  secondary: const Icon(Icons.chat_bubble_outline_outlined),
                  value: settings['inAppEnabled'] as bool,
                  onChanged: (v) => ref
                      .read(notificationsProvider.notifier)
                      .update('inAppEnabled', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Notification Sound'),
                  secondary: const Icon(Icons.volume_up_outlined),
                  value: settings['soundEnabled'] as bool,
                  onChanged: (v) => ref
                      .read(notificationsProvider.notifier)
                      .update('soundEnabled', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Vibration'),
                  secondary: const Icon(Icons.vibration_outlined),
                  value: settings['vibrationEnabled'] as bool,
                  onChanged: (v) => ref
                      .read(notificationsProvider.notifier)
                      .update('vibrationEnabled', v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
