import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:audio_service/audio_service.dart';
import 'package:go_router/go_router.dart';
import '../../core/audio/audio_handler.dart';
import '../../core/audio/audio_factory.dart';
import '../../core/theme/adaptive_theme_provider.dart';
import '../../core/theme/visualizer_effect.dart';
import '../../shared/models/unified.dart';
import '../../shared/utils/image_precache.dart';
import '../../shared/widgets/optimized_image.dart';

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
  UnifiedTrack? _currentTrack;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _initAudioHandler();
  }

  Future<void> _precacheAlbumArt(String? coverUrl) async {
    if (coverUrl == null || coverUrl.isEmpty) return;
    await precacheNetworkImage(context, coverUrl);
  }

  Future<void> _initAudioHandler() async {
    _audioHandler = await AudioFactory.getAudioHandler();

    final currentTrack = _audioHandler?.mediaItem.value;
    if (currentTrack != null) {
      await _precacheAlbumArt(currentTrack.artUri?.toString());
    }

    _audioHandler?.playbackState.listen((state) {
      if (mounted) setState(() {});
    });

    _audioHandler?.mediaItem.listen((item) {
      if (mounted && item != null) {
        _precacheAlbumArt(item.artUri?.toString());
        setState(() => _currentTrack = _convertMediaItem(item));
      }
    });
  }

  UnifiedTrack? _convertMediaItem(MediaItem item) {
    return UnifiedTrack(
      id: item.id,
      sourceId: item.id,
      platform: Platform.spotify,
      title: item.title,
      artists: [],
      album: UnifiedAlbum(
        id: item.id,
        sourceId: item.id,
        platform: Platform.spotify,
        title: item.album ?? '',
        coverUrl: item.artUri?.toString() ?? 'https://via.placeholder.com/300',
        releaseDate: DateTime.now(),
      ),
      durationMs: item.duration?.inMilliseconds ?? 0,
      lastPlayed: DateTime.now(),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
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
    final playbackState = _audioHandler?.playbackState.value;
    final isPlaying = playbackState?.playing ?? false;
    final position = playbackState?.updatePosition ?? Duration.zero;
    final duration = _audioHandler?.player.duration ?? Duration.zero;
    final progress = duration.inMilliseconds > 0
        ? position.inMilliseconds / duration.inMilliseconds
        : 0.0;

    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              theme.scaffoldBackgroundColor,
              theme.colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // App Bar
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

              // Album Art & Track Info
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    children: [
                      const SizedBox(height: 20),

                      // Album Art with Visualizer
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
                              // Album Art
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: OptimizedNetworkImage(
                                  imageUrl: _currentTrack?.album.coverUrl ??
                                      'https://via.placeholder.com/300',
                                  width: _isExpanded ? 300 : 250,
                                  height: _isExpanded ? 300 : 250,
                                  fit: BoxFit.cover,
                                  errorWidget: (context, url, error) =>
                                      Container(
                                    width: _isExpanded ? 300 : 250,
                                    height: _isExpanded ? 300 : 250,
                                    color: theme
                                        .colorScheme.surfaceContainerHighest,
                                    child:
                                        const Icon(Icons.music_note, size: 64),
                                  ),
                                ),
                              ),

                              // Visualizer overlay when playing
                              if (isPlaying && _isExpanded)
                                Positioned.fill(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: VisualizerEffect(
                                      animationSpeed: ref
                                          .read(adaptiveThemeProvider)
                                          .animationSpeed,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Track Info
                      Text(
                        _currentTrack?.title ?? 'Unknown Track',
                        style: theme.currentTheme.textTheme.headlineMedium
                            ?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _currentTrack?.artistNames ?? 'Unknown Artist',
                        style:
                            theme.currentTheme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _currentTrack?.album.title ?? 'Unknown Album',
                        style:
                            theme.currentTheme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 32),

                      // Progress Bar
                      Column(
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 8),
                              activeTrackColor: theme.primaryColor,
                              inactiveTrackColor: theme.colorScheme.outline,
                              thumbColor: theme.primaryColor,
                            ),
                            child: Slider(
                              value: progress.clamp(0.0, 1.0),
                              onChanged: (value) {
                                _audioHandler?.seek(Duration(
                                  milliseconds:
                                      (duration.inMilliseconds * value).round(),
                                ));
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDuration(position),
                                  style: theme.currentTheme.textTheme.bodySmall,
                                ),
                                Text(
                                  _formatDuration(duration),
                                  style: theme.currentTheme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 32),

                      // Playback Controls
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Shuffle
                          IconButton(
                            icon: const Icon(Icons.shuffle),
                            color: theme.colorScheme.onSurfaceVariant,
                            onPressed: () {},
                          ),

                          // Previous
                          IconButton(
                            icon: const Icon(Icons.skip_previous, size: 36),
                            color: theme.primaryColor,
                            onPressed: () => _audioHandler?.skipToPrevious(),
                          ),

                          // Play/Pause
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 24),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: theme.primaryColor,
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      theme.primaryColor.withValues(alpha: 0.4),
                                  blurRadius: 20,
                                  spreadRadius: 5,
                                ),
                              ],
                            ),
                            child: IconButton(
                              icon: Icon(
                                isPlaying ? Icons.pause : Icons.play_arrow,
                                size: 36,
                                color: theme.colorScheme.onPrimary,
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

                          // Next
                          IconButton(
                            icon: const Icon(Icons.skip_next, size: 36),
                            color: theme.primaryColor,
                            onPressed: () => _audioHandler?.skipToNext(),
                          ),

                          // Repeat
                          IconButton(
                            icon: const Icon(Icons.repeat),
                            color: theme.colorScheme.onSurfaceVariant,
                            onPressed: () {},
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Additional Controls
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.queue_music),
                            onPressed: () {},
                          ),
                          const SizedBox(width: 24),
                          IconButton(
                            icon: const Icon(Icons.equalizer),
                            onPressed: () {},
                          ),
                          const SizedBox(width: 24),
                          IconButton(
                            icon: const Icon(Icons.volume_up),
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
