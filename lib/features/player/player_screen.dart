import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/audio/audio_handler.dart';
import '../../core/theme/adaptive_theme_provider.dart';
import '../../core/theme/visualizer_effect.dart';
import '../../shared/models/unified.dart';
import '../../shared/providers/player_providers.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/maybe_colors.dart';
import '../../shared/widgets/maybe_widgets.dart';
import 'queue_sheet.dart';

/// Full-screen now playing. The background glow and accent come from the
/// album art through [adaptiveThemeProvider].
class PlayerScreen extends ConsumerStatefulWidget {
  final String trackId;
  const PlayerScreen({required this.trackId, super.key});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> with SingleTickerProviderStateMixin {
  /// Slow 1.0 → 1.05 zoom on the cover while playing (DESIGN_SYSTEM.md, 7.4).
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  );
  double? _dragValue;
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
    _breath.dispose();
    super.dispose();
  }

  SoundBridgeAudioHandler? get _handler => ref.read(audioHandlerProvider).valueOrNull;

  void _close() {
    final router = GoRouter.of(context);
    router.canPop() ? router.pop() : router.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final track = ref.watch(currentTrackProvider).valueOrNull;
    final isPlaying = ref.watch(isPlayingProvider);
    final position = ref.watch(positionProvider).valueOrNull ?? Duration.zero;
    final duration = ref.watch(durationProvider).valueOrNull ??
        Duration(milliseconds: track?.durationMs ?? 0);
    final shuffle = ref.watch(shuffleModeProvider);
    final repeat = ref.watch(repeatModeProvider);
    final theme = ref.watch(adaptiveThemeProvider);
    final accent = theme.accentColor;
    final glow = theme.glowColor;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    if (isPlaying && !reduceMotion && !_breath.isAnimating) {
      _breath.repeat(reverse: true);
    } else if ((!isPlaying || reduceMotion) && _breath.isAnimating) {
      _breath.stop();
    }

    final total = duration.inMilliseconds;
    final progress = total > 0 ? (position.inMilliseconds / total).clamp(0.0, 1.0) : 0.0;
    final shown = _dragValue ?? progress;
    final shownPosition = Duration(milliseconds: (total * shown).round());
    final remaining = duration - shownPosition;

    return Scaffold(
      backgroundColor: Color.alphaBlend(glow.withValues(alpha: 0.12), MaybeColors.ink),
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeInOutCubic,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.62),
                  radius: 1.1,
                  colors: [
                    glow.withValues(alpha: 0.62),
                    glow.withValues(alpha: 0.18),
                    MaybeColors.ink.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.45, 0.85],
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final artSize = (constraints.maxWidth - 40).clamp(200.0, 420.0);
                final compactHeight = constraints.maxHeight < 720;
                final art = compactHeight ? artSize * 0.82 : artSize;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          _TopBar(onClose: _close, source: track == null ? null : MaybeColors.platformName(track.platform)),
                          const Spacer(),
                          GestureDetector(
                            onHorizontalDragEnd: (d) {
                              final v = d.primaryVelocity ?? 0;
                              if (v < -300) _handler?.skipToNext();
                              if (v > 300) _handler?.skipToPrevious();
                            },
                            child: Hero(
                              tag: 'now-playing-art',
                              child: ScaleTransition(
                                scale: Tween(begin: 1.0, end: 1.05).animate(
                                  CurvedAnimation(parent: _breath, curve: Curves.easeInOutSine),
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: const [
                                      BoxShadow(color: Color(0x40000000), blurRadius: 40, spreadRadius: -6),
                                    ],
                                  ),
                                  child: CoverArt(
                                    url: track?.album.coverUrl,
                                    seed: track?.album.id ?? 'none',
                                    size: art,
                                    radius: 20,
                                    overlay: isPlaying && !reduceMotion
                                        ? Align(
                                            alignment: Alignment.bottomCenter,
                                            child: FractionallySizedBox(
                                              heightFactor: 0.28,
                                              widthFactor: 1,
                                              child: Opacity(
                                                opacity: 0.22,
                                                child: VisualizerEffect(animationSpeed: theme.animationSpeed),
                                              ),
                                            ),
                                          )
                                        : null,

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
                              ),
                            ),
                          ),
                          const Spacer(),
                          _TitleRow(track: track, accent: accent),
                          const SizedBox(height: 12),
                          if (track != null)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  MetaPill(
                                    '${MaybeColors.platformName(track.platform)} · ${track.bitrate} kbps',
                                    tint: MaybeColors.forPlatform(track.platform),
                                  ),
                                  MetaPill('mood: ${theme.currentMood.name}'),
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
                          const SizedBox(height: 18),
                          Semantics(
                            label: 'Seek',
                            value: '${_fmt(shownPosition)} of ${_fmt(duration)}',
                            child: Slider(
                              value: shown,
                              onChanged: total > 0 ? (v) => setState(() => _dragValue = v) : null,
                              onChangeEnd: (v) {
                                _handler?.seek(Duration(milliseconds: (total * v).round()));
                                setState(() => _dragValue = null);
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
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(_fmt(shownPosition), style: MaybeText.meta.copyWith(color: MaybeColors.paperDim)),
                                Text('-${_fmt(remaining.isNegative ? Duration.zero : remaining)}',
                                    style: MaybeText.meta.copyWith(color: MaybeColors.paperDim)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          _Controls(
                            isPlaying: isPlaying,
                            shuffle: shuffle,
                            repeat: repeat,
                            accent: accent,
                            onShuffle: () {
                              final next = !shuffle;
                              ref.read(shuffleModeProvider.notifier).state = next;
                              _handler?.setShuffleMode(next ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none);
                            },
                            onRepeat: () {
                              final next = PlayerRepeatMode.values[(repeat.index + 1) % PlayerRepeatMode.values.length];
                              ref.read(repeatModeProvider.notifier).state = next;
                              _handler?.setRepeatMode(switch (next) {
                                PlayerRepeatMode.off => AudioServiceRepeatMode.none,
                                PlayerRepeatMode.one => AudioServiceRepeatMode.one,
                                PlayerRepeatMode.all => AudioServiceRepeatMode.all,
                              });
                            },
                            onPrevious: () => _handler?.skipToPrevious(),
                            onNext: () => _handler?.skipToNext(),
                            onPlayPause: () => isPlaying ? _handler?.pause() : _handler?.play(),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton.icon(
                                onPressed: () {},
                                icon: const Icon(Icons.speaker_group_outlined, size: 18),
                                label: const Text('This device'),
                                style: TextButton.styleFrom(foregroundColor: MaybeColors.paperDim),
                              ),
                              TextButton.icon(
                                onPressed: () => showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  showDragHandle: false,
                                  backgroundColor: Colors.transparent,
                                  builder: (_) => const QueueSheet(),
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
                                icon: const Icon(Icons.queue_music_rounded, size: 18),
                                label: const Text('Up next'),
                                style: TextButton.styleFrom(foregroundColor: MaybeColors.paperDim),
                              ),
                            ],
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
                          SizedBox(height: compactHeight ? 4 : 12),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class _TopBar extends StatelessWidget {
  final VoidCallback onClose;
  final String? source;
  const _TopBar({required this.onClose, this.source});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close player',
            onPressed: onClose,
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('NOW PLAYING', style: MaybeText.eyebrow.copyWith(fontSize: 10, color: MaybeColors.paperDim)),
                if (source != null)
                  Text('from $source', style: Theme.of(context).textTheme.titleSmall),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Play on several phones',
            onPressed: () => GoRouter.of(context).push('/group'),
            icon: const Icon(Icons.speaker_group_outlined),
          ),
          IconButton(
            tooltip: 'More options',
            onPressed: () {},
            icon: const Icon(Icons.more_horiz_rounded),
          ),
        ],
      ),
    );
  }
}

class _TitleRow extends StatelessWidget {
  final UnifiedTrack? track;
  final Color accent;
  const _TitleRow({required this.track, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track?.title ?? 'Nothing playing',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 4),
              Text(
                track == null ? 'Pick something from your library' : track!.artistNames,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: MaybeColors.paperDim),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        IconButton(
          tooltip: 'Save to library',
          onPressed: track == null ? null : () {},
          icon: Icon(Icons.favorite_border_rounded, color: accent),
          style: IconButton.styleFrom(
            fixedSize: const Size(44, 44),
            side: const BorderSide(color: MaybeColors.chipBorder),
          ),
        ),
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  final bool isPlaying;
  final bool shuffle;
  final PlayerRepeatMode repeat;
  final Color accent;
  final VoidCallback onShuffle;
  final VoidCallback onRepeat;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPlayPause;

  const _Controls({
    required this.isPlaying,
    required this.shuffle,
    required this.repeat,
    required this.accent,
    required this.onShuffle,
    required this.onRepeat,
    required this.onPrevious,
    required this.onNext,
    required this.onPlayPause,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: shuffle ? 'Shuffle on' : 'Shuffle off',
          isSelected: shuffle,
          onPressed: onShuffle,
          icon: Icon(Icons.shuffle_rounded, color: shuffle ? accent : MaybeColors.paperDim),
        ),
        IconButton(
          tooltip: 'Previous',
          iconSize: 38,
          onPressed: onPrevious,
          icon: const Icon(Icons.skip_previous_rounded),
        ),
        SizedBox(
          width: 76,
          height: 76,
          child: IconButton(
            tooltip: isPlaying ? 'Pause' : 'Play',
            onPressed: onPlayPause,
            style: IconButton.styleFrom(
              backgroundColor: MaybeColors.paper,
              foregroundColor: MaybeColors.ink,
            ),
            iconSize: 36,
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
              child: Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                key: ValueKey(isPlaying),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Next',
          iconSize: 38,
          onPressed: onNext,
          icon: const Icon(Icons.skip_next_rounded),
        ),
        IconButton(
          tooltip: switch (repeat) {
            PlayerRepeatMode.off => 'Repeat off',
            PlayerRepeatMode.all => 'Repeat all',
            PlayerRepeatMode.one => 'Repeat one',
          },
          onPressed: onRepeat,
          icon: Icon(
            repeat == PlayerRepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
            color: repeat == PlayerRepeatMode.off ? MaybeColors.paperDim : accent,
          ),
        ),
      ],
    );
  }
}
