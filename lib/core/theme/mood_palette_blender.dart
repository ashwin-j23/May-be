import 'package:flutter/material.dart';
import '../../shared/models/unified.dart';
import '../../src/rust/api/theme.dart' as rs;
import '../native/convert.dart';
import '../native/maybe_core.dart';

class MoodPaletteBlender {
  /// Mixes the album palette with the [mood] preset. Weights are how far
  /// each role moves toward the preset (0 = pure album art).
  static ColorPalette blend({
    required ColorPalette extracted,
    required MoodTag mood,
    required AudioFeatures features,
  }) {
    if (MaybeCore.isReady) {
      return RustConvert.paletteFrom(rs.blendPalette(
        extracted: RustConvert.palette(extracted),
        mood: RustConvert.mood(mood),
        energy: features.energy,
      ));
    }
    final preset = MoodThemeConfig.presets[mood]!;
    final energyFactor = features.energy.clamp(0.0, 1.0);

    // The album art leads; the mood preset nudges it. Energetic tracks lean
    // a little further toward their preset so the shift is noticeable.
    final primaryWeight = 0.18 + (energyFactor * 0.10);
    final secondaryWeight = 0.22 + (energyFactor * 0.10);
    final accentWeight = 0.25 + (energyFactor * 0.10);
    final backgroundWeight = 0.12;
    final surfaceWeight = 0.12;

    return ColorPalette(
      primary: _lerpColor(extracted.primary, preset.primary, primaryWeight),
      secondary:
          _lerpColor(extracted.secondary, preset.secondary, secondaryWeight),
      accent: _lerpColor(extracted.accent, preset.accent, accentWeight),
      background:
          _lerpColor(extracted.background, preset.background, backgroundWeight),
      surface: _lerpColor(extracted.surface, preset.background, surfaceWeight),
    );
  }

  static Color _lerpColor(Color a, Color b, double weight) {
    final hslA = HSLColor.fromColor(a);
    final hslB = HSLColor.fromColor(b);

    // Move the hue at most 24° toward the preset, so an amber cover stays
    // amber-ish instead of sliding through unrelated hues (e.g. lime).
    var hue = _lerpHue(hslA.hue, hslB.hue, weight);
    var delta = ((hue - hslA.hue + 540) % 360) - 180;
    delta = delta.clamp(-24.0, 24.0);
    hue = (hslA.hue + delta + 360) % 360;
    final saturation = _lerp(hslA.saturation, hslB.saturation, weight);
    final lightness = _lerp(hslA.lightness, hslB.lightness, weight);

    return HSLColor.fromAHSL(1.0, hue, saturation, lightness).toColor();
  }

  static double _lerp(double a, double b, double t) {
    return a + (b - a) * t;
  }

  static double _lerpHue(double a, double b, double t) {
    final diff = (b - a).abs();
    if (diff > 180) {
      if (a < b) {
        a += 360;
      } else {
        b += 360;
      }
    }
    final result = _lerp(a, b, t);
    return (result % 360 + 360) % 360;
  }

  static Brightness deriveBrightness(Color background) {
    return background.computeLuminance() > 0.5
        ? Brightness.light
        : Brightness.dark;
  }

  static ColorScheme generateColorScheme({
    required ColorPalette palette,
    required Brightness brightness,
  }) {
    return ColorScheme(
      primary: palette.primary,
      primaryContainer: palette.primary.withValues(alpha: 0.12),
      secondary: palette.secondary,
      secondaryContainer: palette.secondary.withValues(alpha: 0.12),
      tertiary: palette.accent,
      tertiaryContainer: palette.accent.withValues(alpha: 0.12),
      surface: palette.surface,
      surfaceContainerHighest: palette.surface.withValues(alpha: 0.92),
      error: const Color(0xFFB3261E),
      onPrimary: MoodPaletteBlender.contrastColor(palette.primary),
      onSecondary: MoodPaletteBlender.contrastColor(palette.secondary),
      onSurface: MoodPaletteBlender.contrastColor(palette.surface),
      onError: Colors.white,
      brightness: brightness,
    );
  }

  static Color contrastColor(Color color) {
    return color.computeLuminance() > 0.5 ? Colors.black : Colors.white;
  }
}
