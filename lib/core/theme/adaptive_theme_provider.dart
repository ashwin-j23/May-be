import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/unified.dart';
import 'album_color_extractor.dart';
import 'mood_detector.dart';
import 'mood_palette_blender.dart';

final adaptiveThemeProvider =
    ChangeNotifierProvider<AdaptiveThemeNotifier>((ref) {
  return AdaptiveThemeNotifier();
});

class AdaptiveThemeNotifier extends ChangeNotifier {
  ThemeData _currentTheme = ThemeData.light();
  ColorPalette _currentPalette = const ColorPalette(
    primary: Color(0xFF1DB954),
    secondary: Color(0xFF191414),
    accent: Color(0xFF1ED760),
    background: Color(0xFFFAFAFA),
    surface: Color(0xFFFFFFFF),
  );
  MoodTag _currentMood = MoodTag.chill;
  double _animationSpeed = 1.0;
  bool _isTransitioning = false;

  ThemeData get currentTheme => _currentTheme;
  ColorPalette get currentPalette => _currentPalette;
  MoodTag get currentMood => _currentMood;
  double get animationSpeed => _animationSpeed;
  bool get isTransitioning => _isTransitioning;
  Color get primaryColor => _currentPalette.primary;
  ColorScheme get colorScheme => _currentTheme.colorScheme;
  Color get scaffoldBackgroundColor => _currentTheme.scaffoldBackgroundColor;

  Future<void> applyTrackTheme(UnifiedTrack track) async {
    try {
      _isTransitioning = true;
      notifyListeners();

      final extracted = await AlbumColorExtractor.extractFromUrl(
        track.album.coverUrl,
      );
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

      _currentTheme = ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        brightness: brightness,
        scaffoldBackgroundColor: blended.background,
        cardTheme: CardThemeData(
          color: blended.surface,
          elevation: _deriveElevation(brightness),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: colorScheme.onSurface.withValues(alpha: 0.08),
              width: 1,
            ),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: blended.primary,
            foregroundColor: MoodPaletteBlender.contrastColor(blended.primary),
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: blended.primary,
            side: BorderSide(color: blended.primary),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: blended.primary,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
        bottomNavigationBarTheme: BottomNavigationBarThemeData(
          backgroundColor: blended.surface.withValues(alpha: 0.95),
          elevation: 8,
          selectedItemColor: blended.primary,
          unselectedItemColor: colorScheme.onSurface.withValues(alpha: 0.6),
          type: BottomNavigationBarType.fixed,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: blended.surface.withValues(alpha: 0.85),
          elevation: 0,
          scrolledUnderElevation: 4,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: colorScheme.onSurface,
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
        ),
        pageTransitionsTheme: PageTransitionsTheme(
          builders: {
            TargetPlatform.android: _AdaptiveTransitionBuilder(_animationSpeed),
            TargetPlatform.iOS: _AdaptiveTransitionBuilder(_animationSpeed),
            TargetPlatform.macOS: _AdaptiveTransitionBuilder(_animationSpeed),
            TargetPlatform.windows: _AdaptiveTransitionBuilder(_animationSpeed),
            TargetPlatform.linux: _AdaptiveTransitionBuilder(_animationSpeed),
          },
        ),
        sliderTheme: SliderThemeData(
          activeTrackColor: blended.primary,
          inactiveTrackColor: blended.primary.withValues(alpha: 0.3),
          thumbColor: blended.primary,
          overlayColor: blended.primary.withValues(alpha: 0.2),
          trackHeight: 4,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
        ),
        progressIndicatorTheme: ProgressIndicatorThemeData(
          color: blended.primary,
          linearTrackColor: blended.primary.withValues(alpha: 0.2),
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return blended.primary;
            }
            return colorScheme.outline;
          }),
          trackColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return blended.primary.withValues(alpha: 0.5);
            }
            return colorScheme.outline.withValues(alpha: 0.3);
          }),
        ),
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return blended.primary;
            }
            return null;
          }),
        ),
        radioTheme: RadioThemeData(
          fillColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return blended.primary;
            }
            return null;
          }),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: blended.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: colorScheme.outline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: blended.primary, width: 2),
          ),
        ),
      );

      _isTransitioning = false;
      notifyListeners();
    } catch (e) {
      _isTransitioning = false;
      resetToDefault();
    }
  }

  void resetToDefault() {
    _currentPalette = const ColorPalette(
      primary: Color(0xFF1DB954),
      secondary: Color(0xFF191414),
      accent: Color(0xFF1ED760),
      background: Color(0xFFFAFAFA),
      surface: Color(0xFFFFFFFF),
    );
    _currentMood = MoodTag.chill;
    _animationSpeed = 1.0;

    _currentTheme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1DB954),
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: const Color(0xFFFAFAFA),
    );

    notifyListeners();
  }

  static double _deriveElevation(Brightness brightness) {
    return brightness == Brightness.dark ? 4 : 2;
  }
}

class _AdaptiveTransitionBuilder extends PageTransitionsBuilder {
  final double speed;
  const _AdaptiveTransitionBuilder(this.speed);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: animation,
        curve: Curves.easeInOutCubic,
      ),
      child: child,
    );
  }
}
