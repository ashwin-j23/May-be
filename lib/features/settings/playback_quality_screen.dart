import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PlaybackQualityNotifier extends StateNotifier<Map<String, dynamic>> {
  PlaybackQualityNotifier()
      : super({
          'streamingQuality': 'veryHigh',
          'downloadQuality': 'high',
          'gaplessPlayback': true,
          'crossfade': false,
          'crossfadeDuration': 2,
          'audioNormalization': true,
          'volumeNormalization': false,
          'normalizationTarget': -16,
          'skipSilence': false,
          'bufferDuration': 40,
        });

  void update(String key, dynamic value) {
    state = Map<String, dynamic>.from(state)..[key] = value;
  }
}

final playbackQualityProvider =
    StateNotifierProvider<PlaybackQualityNotifier, Map<String, dynamic>>((ref) {
  return PlaybackQualityNotifier();
});

class PlaybackQualityScreen extends ConsumerWidget {
  const PlaybackQualityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(playbackQualityProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Playback Quality')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Streaming Quality'),
                  subtitle: const Text('Quality when streaming online'),
                  trailing: DropdownButton<String>(
                    value: settings['streamingQuality'] as String,
                    items: const [
                      DropdownMenuItem(
                          value: 'lossless', child: Text('Lossless (FLAC)')),
                      DropdownMenuItem(
                          value: 'veryHigh',
                          child: Text('Very High (320kbps)')),
                      DropdownMenuItem(
                          value: 'high', child: Text('High (256kbps)')),
                      DropdownMenuItem(
                          value: 'medium', child: Text('Medium (128kbps)')),
                    ],
                    onChanged: (v) {
                      if (v != null)
                        ref
                            .read(playbackQualityProvider.notifier)
                            .update('streamingQuality', v);
                    },
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Download Quality'),
                  subtitle: const Text('Quality for offline downloads'),
                  trailing: DropdownButton<String>(
                    value: settings['downloadQuality'] as String,
                    items: const [
                      DropdownMenuItem(
                          value: 'lossless', child: Text('Lossless (FLAC)')),
                      DropdownMenuItem(
                          value: 'veryHigh',
                          child: Text('Very High (320kbps)')),
                      DropdownMenuItem(
                          value: 'high', child: Text('High (256kbps)')),
                    ],
                    onChanged: (v) {
                      if (v != null)
                        ref
                            .read(playbackQualityProvider.notifier)
                            .update('downloadQuality', v);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Gapless Playback'),
                  subtitle: const Text(
                      'Seamless transitions between tracks in an album'),
                  secondary: const Icon(Icons.album_outlined),
                  value: settings['gaplessPlayback'] as bool,
                  onChanged: (v) => ref
                      .read(playbackQualityProvider.notifier)
                      .update('gaplessPlayback', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Crossfade'),
                  subtitle: Text(
                      '${settings['crossfadeDuration']} second crossfade between tracks'),
                  secondary: const Icon(Icons.gradient),
                  value: settings['crossfade'] as bool,
                  onChanged: (v) => ref
                      .read(playbackQualityProvider.notifier)
                      .update('crossfade', v),
                ),
                if (settings['crossfade'] as bool)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.timer_outlined, size: 20),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Slider(
                            value: (settings['crossfadeDuration'] as num)
                                .toDouble(),
                            min: 1,
                            max: 12,
                            divisions: 11,
                            label: '${settings['crossfadeDuration']}s',
                            onChanged: (v) => ref
                                .read(playbackQualityProvider.notifier)
                                .update('crossfadeDuration', v.round()),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Audio Normalization'),
                  subtitle: const Text('Normalize volume across all tracks'),
                  secondary: const Icon(Icons.volume_up_outlined),
                  value: settings['audioNormalization'] as bool,
                  onChanged: (v) => ref
                      .read(playbackQualityProvider.notifier)
                      .update('audioNormalization', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Volume Normalization'),
                  subtitle: const Text('Match loudness to target level'),
                  secondary: const Icon(Icons.surround_sound_outlined),
                  value: settings['volumeNormalization'] as bool,
                  onChanged: (v) => ref
                      .read(playbackQualityProvider.notifier)
                      .update('volumeNormalization', v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Skip Silence'),
                  subtitle: const Text('Skip silent sections in tracks'),
                  secondary: const Icon(Icons.hearing_disabled_outlined),
                  value: settings['skipSilence'] as bool,
                  onChanged: (v) => ref
                      .read(playbackQualityProvider.notifier)
                      .update('skipSilence', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              title: const Text('Playback Buffer'),
              subtitle: Text('${settings['bufferDuration']} seconds ahead'),
              leading: const Icon(Icons.storage),
              trailing: Slider(
                value: (settings['bufferDuration'] as num).toDouble(),
                min: 10,
                max: 120,
                divisions: 22,
                label: '${settings['bufferDuration']}s',
                onChanged: (v) => ref
                    .read(playbackQualityProvider.notifier)
                    .update('bufferDuration', v.round()),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Higher quality uses more data. Lossless streaming requires a premium subscription.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
