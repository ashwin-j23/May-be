import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/unified.dart';
import 'album_color_extractor.dart';
import 'mood_detector.dart';

final adaptiveThemeProvider = ChangeNotifierProvider<AdaptiveThemeNotifier>((ref) {
  return AdaptiveThemeNotifier();
});

class AdaptiveThemeNotifier extends ChangeNotifier {
  ThemeData _currentTheme = ThemeData.light();
  Color _primaryColor = Colors.blue;
  Color _secondaryColor = Colors.purple;
  double _animationSpeed = 1.0;

  ThemeData get currentTheme => _currentTheme;
  Color get primaryColor => _primaryColor;
  Color get secondaryColor => _secondaryColor;
  ColorScheme get colorScheme => _currentTheme.colorScheme;
  Color get scaffoldBackgroundColor => _currentTheme.scaffoldBackgroundColor;
  double get animationSpeed => _animationSpeed;

  Future<void> applyTrackTheme(UnifiedTrack track) async {
    try {
      final palette = await AlbumColorExtractor.extractFromUrl(track.album.coverUrl);
      final mood = MoodDetector.detect(track);
      final moodConfig = MoodThemeConfig.presets[mood]!;

      _primaryColor = palette.primary;
      _secondaryColor = palette.secondary;
      _animationSpeed = moodConfig.animationSpeed;

      final brightness = palette.background.computeLuminance() > 0.5
          ? Brightness.light
          : Brightness.dark;

      _currentTheme = ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: palette.primary,
          brightness: brightness,
        ),
        scaffoldBackgroundColor: palette.background,
        cardTheme: CardThemeData(
          color: palette.surface,
          elevation: 4,
        ),
        pageTransitionsTheme: PageTransitionsTheme(
          builders: {
            TargetPlatform.android: _FadeTransitionBuilder(_animationSpeed),
            TargetPlatform.iOS: _FadeTransitionBuilder(_animationSpeed),
          },
        ),
      );

      notifyListeners();
    } catch (e) {
      // Fallback to default theme on error
      resetToDefault();
    }
  }

  void resetToDefault() {
    _primaryColor = Colors.blue;
    _secondaryColor = Colors.purple;
    _animationSpeed = 1.0;

    _currentTheme = ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.light,
      ),
    );

    notifyListeners();
  }
}

class _FadeTransitionBuilder extends PageTransitionsBuilder {
  final double speed;
  const _FadeTransitionBuilder(this.speed);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final duration = Duration(milliseconds: (300 / speed).round());
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: animation,
        curve: Curves.easeInOut,
      ),
      child: child,
    );
  }
}