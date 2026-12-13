import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maybe/core/theme/adaptive_theme_provider.dart';
import 'package:maybe/shared/providers/player_providers.dart';

class QueueSheet extends ConsumerStatefulWidget {
  const QueueSheet({super.key});

  @override
  ConsumerState<QueueSheet> createState() => _QueueSheetState();
}

class _QueueSheetState extends ConsumerState<QueueSheet> {
  @override
  Widget build(BuildContext context) {
    final queueAsync = ref.watch(queueProvider);
    final queueIndexAsync = ref.watch(queueIndexProvider);
    final theme = ref.watch(adaptiveThemeProvider);
    final currentTheme = theme.currentTheme;

    return Container(
      decoration: BoxDecoration(
        color: currentTheme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: currentTheme.colorScheme.outline.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Play Queue',
                  style: currentTheme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          queueAsync.when(
            data: (queue) {
              if (queue.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'Queue is empty',
                    style: currentTheme.textTheme.bodyMedium?.copyWith(
                      color: currentTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }

              final currentIndex = queueIndexAsync.value ?? -1;

              return Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: queue.length,
                  itemBuilder: (context, index) {
                    final track = queue[index];
                    final isCurrent = index == currentIndex;

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          track.album.coverUrl,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 48,
                            height: 48,
                            color: currentTheme
                                .colorScheme.surfaceContainerHighest,
                            child: Icon(Icons.music_note, size: 24),
                          ),
                        ),
                      ),
                      title: Text(
                        track.title,
                        style: currentTheme.textTheme.titleMedium?.copyWith(
                          fontWeight:
                              isCurrent ? FontWeight.bold : FontWeight.normal,
                          color: isCurrent ? theme.primaryColor : null,
                        ),
                      ),
                      subtitle: Text(
                        track.artistNames,
                        style: currentTheme.textTheme.bodyMedium,
                      ),
                      trailing: isCurrent
                          ? Icon(Icons.volume_up,
                              color: theme.primaryColor, size: 20)
                          : null,
                      onTap: () {
                        ref.read(audioHandlerProvider).when(
                              data: (handler) {
                                handler.skipToQueueItem(index);
                                Navigator.pop(context);
                              },
                              loading: () {},
                              error: (_, __) {},
                            );
                      },
                    );
                  },
                ),
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            ),
            error: (_, __) => Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'Failed to load queue',
                style: currentTheme.textTheme.bodyMedium,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
