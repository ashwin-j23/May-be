import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maybe/core/theme/adaptive_theme_provider.dart';
import 'package:maybe/shared/providers/player_providers.dart';
import 'package:maybe/shared/theme/app_theme.dart';
import 'package:maybe/shared/theme/maybe_colors.dart';
import 'package:maybe/shared/widgets/maybe_widgets.dart';

/// Floating now-playing bar that sits above the tab bar on every tab.
/// Its background is tinted by the current album art.
class MiniPlayer extends ConsumerWidget {
  final VoidCallback onTap;
  const MiniPlayer({required this.onTap, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(currentTrackProvider).valueOrNull;
    if (track == null) return const SizedBox.shrink();

    final isPlaying = ref.watch(isPlayingProvider);
    final position = ref.watch(positionProvider).valueOrNull ?? Duration.zero;
    final duration = ref.watch(durationProvider).valueOrNull ??
        Duration(milliseconds: track.durationMs);
    final progress = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    final theme = ref.watch(adaptiveThemeProvider);
    final background = Color.alphaBlend(
      theme.glowColor.withValues(alpha: 0.28),
      MaybeColors.surface,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Semantics(
        button: true,
        label: 'Now playing: ${track.title} by ${track.artistNames}. Open player',
        excludeSemantics: false,
        child: Material(
          color: background,
          elevation: 0,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 64,
              child: Stack(
        return GestureDetector(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: currentTheme.cardTheme.color ??
                  currentTheme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: primary.withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
                    child: Row(
                      children: [
                        Hero(
                          tag: 'now-playing-art',
                          child: CoverArt(
                            url: track.album.coverUrl,
                            seed: track.album.id,
                            size: 48,
                            radius: 10,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 2),
                              Text.rich(
                                TextSpan(children: [
                                  TextSpan(text: track.artistNames),
                                  TextSpan(
                                    text: '  ·  ${MaybeColors.platformName(track.platform)}',
                                    style: MaybeText.meta.copyWith(color: MaybeColors.paperDim),
                                  ),
                                ]),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: MaybeColors.paperDim),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: isPlaying ? 'Pause' : 'Play',
                          onPressed: () {
                            final handler = ref.read(audioHandlerProvider).valueOrNull;
                            if (handler == null) return;
                            isPlaying ? handler.pause() : handler.play();
                          },
                          style: IconButton.styleFrom(
                            fixedSize: const Size(44, 44),
                            backgroundColor: MaybeColors.paper,
                            foregroundColor: MaybeColors.ink,
                          ),
                          icon: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 150),
                            child: Icon(
                              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              key: ValueKey(isPlaying),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 0,
                    child: ExcludeSemantics(
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 2,
                        color: theme.accentColor,
                        backgroundColor: MaybeColors.paper.withValues(alpha: 0.15),
                      ),
                    ),
                    onPressed: () {
                      ref.read(audioHandlerProvider).when(
                            data: (handler) {
                              if (isPlaying) {
                                handler.pause();
                              } else {
                                handler.play();
                              }
                            },
                            loading: () {},
                            error: (_, __) {},
                          );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
