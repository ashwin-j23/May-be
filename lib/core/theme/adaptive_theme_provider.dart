import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../shared/models/unified.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/maybe_colors.dart';
import 'album_color_extractor.dart';
import 'mood_detector.dart';
import 'mood_palette_blender.dart';

/// Where the chosen [AdaptiveLevel] is kept between launches.
abstract class AdaptivePrefsStore {
  Future<String?> read();
  Future<void> write(String value);
}

class SecureAdaptivePrefsStore implements AdaptivePrefsStore {
  static const _key = 'maybe.adaptive_level';
  final FlutterSecureStorage _storage;
  const SecureAdaptivePrefsStore(
      [this._storage = const FlutterSecureStorage()]);

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String value) async {
    try {
      await _storage.write(key: _key, value: value);
    } catch (_) {
      // Not being able to remember the choice is not worth surfacing.
    }
  }
}

final adaptivePrefsStoreProvider =
    Provider<AdaptivePrefsStore>((ref) => const SecureAdaptivePrefsStore());

final adaptiveThemeProvider =
    ChangeNotifierProvider<AdaptiveThemeNotifier>((ref) {
  return AdaptiveThemeNotifier(store: ref.watch(adaptivePrefsStoreProvider))
    ..loadLevel();
});

/// The Adaptive Theming pipeline from the README:
///
/// 1. fetch the album art and decode it,
/// 2. quantize to 16 levels and rank the dominant colours,
/// 3. build a primary / secondary / accent / background / surface palette,
/// 4. detect the mood from the track's audio features,
/// 5. blend the palette with the mood preset and build the ThemeData.
///
/// [level] decides how much of the app follows the album art. Text colours
/// never change, so every screen stays legible whatever the cover looks like.
class AdaptiveThemeNotifier extends ChangeNotifier {
  AdaptiveThemeNotifier({AdaptivePrefsStore? store}) : _store = store;

  static const ColorPalette _defaultPalette = ColorPalette(
    primary: MaybeColors.ember,
    secondary: MaybeColors.emberDeep,
    accent: MaybeColors.ember,
    background: MaybeColors.ink,
    surface: MaybeColors.surface,
  );

  final AdaptivePrefsStore? _store;

  AdaptiveLevel _level = AdaptiveLevel.full;
  ThemeData _currentTheme = AppTheme.night();
  MaybeTones _tones = MaybeTones.night;
  ColorPalette _currentPalette = _defaultPalette;
  ColorPalette? _albumPalette;
  MoodTag _currentMood = MoodTag.chill;
  double _animationSpeed = 1.0;
  bool _isTransitioning = false;
  String? _themedCoverUrl;
  int _request = 0;

  ThemeData get currentTheme => _currentTheme;
  MaybeTones get tones => _tones;
  AdaptiveLevel get level => _level;
  ColorPalette get currentPalette => _currentPalette;
  MoodTag get currentMood => _currentMood;

  /// Mood-driven motion multiplier: above 1 is livelier, below 1 is calmer.
  double get animationSpeed => _animationSpeed;
  bool get isTransitioning => _isTransitioning;

  /// Readable accent for text, icons and active states.
  Color get accentColor => _tones.accent;

  /// Deeper colour for the ambient glow behind the player and mini player.
  Color get glowColor => _tones.glow;

  /// Second album colour, for gradients next to the accent.
  Color get secondaryColor => _tones.secondary;

  Color get primaryColor => _tones.accent;
  ColorScheme get colorScheme => _currentTheme.colorScheme;
  Color get scaffoldBackgroundColor => _currentTheme.scaffoldBackgroundColor;

  /// Restores the saved level. Safe to call more than once.
  Future<void> loadLevel() async {
    final saved = await _store?.read();
    final match = AdaptiveLevel.values.where((l) => l.name == saved);
    if (match.isNotEmpty && match.first != _level) {
      _level = match.first;
      _rebuild();
    }
  }

  Future<void> setLevel(AdaptiveLevel level) async {
    if (level == _level) return;
    _level = level;
    _rebuild();
    await _store?.write(level.name);
  }

  Future<void> applyTrackTheme(UnifiedTrack track) async {
    // Same cover as the last track: reuse its colours, but still work out
    // this track's own mood and pace below.
    final cached =
        track.album.coverUrl == _themedCoverUrl ? _albumPalette : null;
    final request = ++_request;
    try {
      if (cached == null) {
        _isTransitioning = true;
        notifyListeners();
      }

      final extracted = track.colorPalette ??
          cached ??
          await AlbumColorExtractor.extractFromUrl(track.album.coverUrl);
      // A newer track arrived while this cover was being read.
      if (request != _request) return;

      final mood = MoodDetector.detect(track);
      final features = track.audioFeatures ??
          const AudioFeatures(
            danceability: 0.5,
            energy: 0.5,
            valence: 0.5,
            acousticness: 0.5,
            tempo: 120.0,
          );

      _currentPalette = MoodPaletteBlender.blend(
        extracted: extracted,
        mood: mood,
        features: features,
      );
      _albumPalette = extracted;
      _currentMood = mood;
      _animationSpeed = MoodThemeConfig.presets[mood]!.animationSpeed;
      _themedCoverUrl = track.album.coverUrl;
      _isTransitioning = false;
      _rebuild();
    } catch (e) {
      if (request != _request) return;
      _isTransitioning = false;
      resetToDefault();
    }
  }

  void resetToDefault() {
    _request++;
    _currentPalette = _defaultPalette;
    _albumPalette = null;
    _currentMood = MoodTag.chill;
    _animationSpeed = 1.0;
    _themedCoverUrl = null;
    _rebuild();
  }

  void _rebuild() {
    final album = _albumPalette;
    _tones = album == null
        ? MaybeTones.night
        : MaybeTones.fromAlbum(
            // The blended primary carries the mood; the glow keeps the raw
            // album colour so it still looks like the cover.
            primary: _currentPalette.primary,
            secondary: _currentPalette.secondary,
            level: _level,
          );
    if (album != null && _level != AdaptiveLevel.off) {
      _tones = MaybeTones(
        ground: _tones.ground,
        surface: _tones.surface,
        surfaceHigh: _tones.surfaceHigh,
        accent: _tones.accent,
        secondary: _tones.secondary,
        glow: MaybeColors.glowFrom(album.primary),
      );
    }
    _currentTheme = AppTheme.night(tones: _tones);
    notifyListeners();
  }
}
