import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/unified.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/maybe_colors.dart';
import 'album_color_extractor.dart';
import 'mood_detector.dart';
import 'mood_palette_blender.dart';

final adaptiveThemeProvider =
    ChangeNotifierProvider<AdaptiveThemeNotifier>((ref) {
  return AdaptiveThemeNotifier();
});

/// Holds the Night Gallery theme and swaps its accent and glow colours to
/// match the album art (blended with the track's mood) while music plays.
///
/// The ground, text and surfaces never change, so every screen stays legible
/// whatever the cover looks like.
class AdaptiveThemeNotifier extends ChangeNotifier {
  static const ColorPalette _defaultPalette = ColorPalette(
    primary: MaybeColors.ember,
    secondary: MaybeColors.emberDeep,
    accent: MaybeColors.ember,
    background: MaybeColors.ink,
    surface: MaybeColors.surface,
  );

  ThemeData _currentTheme = AppTheme.night();
  ColorPalette _currentPalette = _defaultPalette;
  Color _accent = MaybeColors.ember;
  Color _glow = MaybeColors.ember;
  MoodTag _currentMood = MoodTag.chill;
  double _animationSpeed = 1.0;
  bool _isTransitioning = false;
  String? _themedCoverUrl;

  ThemeData get currentTheme => _currentTheme;
  ColorPalette get currentPalette => _currentPalette;
  MoodTag get currentMood => _currentMood;
  double get animationSpeed => _animationSpeed;
  bool get isTransitioning => _isTransitioning;

  /// Readable accent for text, icons and active states on the ink ground.
  Color get accentColor => _accent;

  /// Deeper colour for the ambient glow behind the player and mini player.
  Color get glowColor => _glow;

  Color get primaryColor => _accent;
  ColorScheme get colorScheme => _currentTheme.colorScheme;
  Color get scaffoldBackgroundColor => _currentTheme.scaffoldBackgroundColor;

  Future<void> applyTrackTheme(UnifiedTrack track) async {
    if (track.album.coverUrl == _themedCoverUrl) return;
    try {
      _isTransitioning = true;
      notifyListeners();

      final extracted = track.colorPalette ??
          await AlbumColorExtractor.extractFromUrl(track.album.coverUrl);
      final mood = MoodDetector.detect(track);
      final features = track.audioFeatures ??
          const AudioFeatures(
            danceability: 0.5,
            energy: 0.5,
            valence: 0.5,
            acousticness: 0.5,
            tempo: 120.0,
          );

      final blended = MoodPaletteBlender.blend(
        extracted: extracted,
        mood: mood,
        features: features,
      );

      final brightness =
          MoodPaletteBlender.deriveBrightness(blended.background);
      final colorScheme = MoodPaletteBlender.generateColorScheme(
        palette: blended,
        brightness: brightness,
      );

      _currentPalette = blended;
      _currentMood = mood;
      _animationSpeed = MoodThemeConfig.presets[mood]!.animationSpeed;
      _accent = MaybeColors.readableAccent(blended.primary);
      _glow = MaybeColors.glowFrom(extracted.primary);
      _currentTheme = AppTheme.night(accent: _accent);
      _themedCoverUrl = track.album.coverUrl;

      _isTransitioning = false;
      notifyListeners();
    } catch (e) {
      _isTransitioning = false;
      resetToDefault();
    }
  }

  void resetToDefault() {
    _currentPalette = _defaultPalette;
    _currentMood = MoodTag.chill;
    _animationSpeed = 1.0;
    _accent = MaybeColors.ember;
    _glow = MaybeColors.ember;
    _themedCoverUrl = null;
    _currentTheme = AppTheme.night();
    notifyListeners();
  }
}
