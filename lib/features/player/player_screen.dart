import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:soundbridge/core/audio/audio_handler.dart';
import 'package:soundbridge/core/audio/audio_factory.dart';
import 'package:soundbridge/core/theme/adaptive_theme_provider.dart';
import 'package:soundbridge/core/theme/visualizer_effect.dart';
import 'package:soundbridge/shared/providers/player_providers.dart';
import 'queue_sheet.dart';

class PlayerScreen extends ConsumerStatefulWidget {
  final String trackId;
  const PlayerScreen({required this.trackId, super.key});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  SoundBridgeAudioHandler? _audioHandler;
  bool _isExpanded = false;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _initAudioHandler();
  }

  Future<void> _initAudioHandler() async {
    try {
      _audioHandler = await AudioFactory.getAudioHandler();
      _audioHandler?.playbackState.listen((state) {
        if (mounted) setState(() {});
      });

      if (widget.trackId.isNotEmpty) {
        final queue = ref.read(queueProvider).valueOrNull ?? [];
        final index = queue.indexWhere((t) => t.id == widget.trackId);
        if (index >= 0 && index < queue.length) {
          await _audioHandler!.setQueueFromTracks(queue);
          await _audioHandler!.skipToQueueItem(index);
          await _audioHandler!.play();
        }
      }

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to initialize audio player';
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _audioHandler = null;
    super.dispose();
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _animationController.forward();
      } else {
        _animationController.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(adaptiveThemeProvider);
    final currentTheme = theme.currentTheme;
    final currentTrackAsync = ref.watch(currentTrackProvider);
    final isPlaying = ref.watch(isPlayingProvider);
    final positionAsync = ref.watch(positionProvider);
    final durationAsync = ref.watch(durationProvider);
    final shuffleEnabled = ref.watch(shuffleModeProvider);
    final repeatMode = ref.watch(repeatModeProvider);

    if (_isLoading) {
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                currentTheme.scaffoldBackgroundColor,
                currentTheme.colorScheme.surface,
              ],
            ),
          ),
          child: const Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                currentTheme.scaffoldBackgroundColor,
                currentTheme.colorScheme.surface,
              ],
            ),
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(_errorMessage!, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => _initAudioHandler(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final position = positionAsync.value ?? Duration.zero;
    final duration = durationAsync.value ?? Duration.zero;
    final progress = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    final currentTrack = currentTrackAsync.value;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              currentTheme.scaffoldBackgroundColor,
              currentTheme.colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => GoRouter.of(context).pop(),
                    ),
                    IconButton(
                      icon: const Icon(Icons.more_vert),
                      onPressed: () {},
                    ),
                  ],
                ),
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    children: [
                      const SizedBox(height: 20),

                      GestureDetector(
                        onTap: _toggleExpanded,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                          width: _isExpanded ? 300 : 250,
                          height: _isExpanded ? 300 : 250,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: currentTrack != null
                                    ? Image.network(
                                        currentTrack.album.coverUrl,
                                        width: _isExpanded ? 300 : 250,
                                        height: _isExpanded ? 300 : 250,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: _isExpanded ? 300 : 250,
                                          height: _isExpanded ? 300 : 250,
                                          color: currentTheme.colorScheme.surfaceContainerHighest,
                                          child: const Icon(Icons.music_note, size: 64),
                                        ),
                                      )
                                    : Container(
                                        width: _isExpanded ? 300 : 250,
                                        height: _isExpanded ? 300 : 250,
                                        color: currentTheme.colorScheme.surfaceContainerHighest,
                                        child: const Icon(Icons.music_note, size: 64),
                                      ),
                              ),
                              if (isPlaying && _isExpanded)
                                Positioned.fill(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: VisualizerEffect(
                                      animationSpeed: theme.animationSpeed,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      if (currentTrack != null) ...[
                        Text(
                          currentTrack.title,
                          style: currentTheme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          currentTrack.artistNames,
                          style: currentTheme.textTheme.titleMedium?.copyWith(
                            color: currentTheme.colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          currentTrack.album.title,
                          style: currentTheme.textTheme.bodyMedium?.copyWith(
                            color: currentTheme.colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ] else
                        Column(
                          children: [
                            Text(
                              'No track selected',
                              style: currentTheme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => GoRouter.of(context).pop(),
                              icon: const Icon(Icons.arrow_back),
                              label: const Text('Go Back'),
                            ),
                          ],
                        ),

                      const SizedBox(height: 32),

                      Column(
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                              activeTrackColor: theme.primaryColor,
                              inactiveTrackColor: currentTheme.colorScheme.outline,
                              thumbColor: theme.primaryColor,
                              overlayColor: theme.primaryColor.withValues(alpha: 0.2),
                            ),
                            child: Slider(
                              value: progress.clamp(0.0, 1.0),
                              onChanged: (value) {
                                _audioHandler?.seek(Duration(
                                  milliseconds: (duration.inMilliseconds * value).round(),
                                ));
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(_formatDuration(position), style: currentTheme.textTheme.bodySmall),
                                Text(_formatDuration(duration), style: currentTheme.textTheme.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 32),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: Icon(
                              shuffleEnabled ? Icons.shuffle : Icons.shuffle,
                              color: shuffleEnabled ? theme.primaryColor : currentTheme.colorScheme.onSurfaceVariant,
                            ),
                            onPressed: () {
                              ref.read(shuffleModeProvider.notifier).state = !shuffleEnabled;
                              _audioHandler?.setShuffleEnabled(!shuffleEnabled);
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.skip_previous, size: 36),
                            color: theme.primaryColor,
                            onPressed: () => _audioHandler?.skipToPrevious(),
                          ),
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 24),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: theme.primaryColor,
                              boxShadow: [
                                BoxShadow(
                                  color: theme.primaryColor.withValues(alpha: 0.4),
                                  blurRadius: 20,
                                  spreadRadius: 5,
                                ),
                              ],
                            ),
                            child: IconButton(
                              icon: Icon(
                                isPlaying ? Icons.pause : Icons.play_arrow,
                                size: 36,
                                color: currentTheme.colorScheme.onPrimary,
                              ),
                              onPressed: () {
                                if (isPlaying) {
                                  _audioHandler?.pause();
                                } else {
                                  _audioHandler?.play();
                                }
                              },
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.skip_next, size: 36),
                            color: theme.primaryColor,
                            onPressed: () => _audioHandler?.skipToNext(),
                          ),
                          IconButton(
                            icon: Icon(
                              repeatMode == PlayerRepeatMode.off ? Icons.repeat : Icons.repeat_one,
                              color: repeatMode == PlayerRepeatMode.off
                                  ? currentTheme.colorScheme.onSurfaceVariant
                                  : theme.primaryColor,
                            ),
                            onPressed: () {
                              final next = PlayerRepeatMode.values[(repeatMode.index + 1) % PlayerRepeatMode.values.length];
                              ref.read(repeatModeProvider.notifier).state = next;
                              _audioHandler?.setRepeatMode(next);
                            },
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.queue_music),
                            color: currentTheme.colorScheme.onSurfaceVariant,
                            onPressed: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (context) => const QueueSheet(),
                              );
                            },
                          ),
                          const SizedBox(width: 24),
                          IconButton(
                            icon: const Icon(Icons.equalizer),
                            color: currentTheme.colorScheme.onSurfaceVariant,
                            onPressed: () {},
                          ),
                          const SizedBox(width: 24),
                          IconButton(
                            icon: const Icon(Icons.volume_up),
                            color: currentTheme.colorScheme.onSurfaceVariant,
                            onPressed: () {},
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
