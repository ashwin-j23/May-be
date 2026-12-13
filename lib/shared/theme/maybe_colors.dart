import 'package:flutter/material.dart';

import '../models/platform.dart';

/// Night Gallery palette: a dark ink ground, warm paper text and one accent.
///
/// The accent is the only colour that changes at runtime: while a track plays
/// it is taken from the album art (see AdaptiveThemeNotifier).
class MaybeColors {
  MaybeColors._();

  static const Color ink = Color(0xFF0E0E11);
  static const Color surface = Color(0xFF1B1B21);
  static const Color surfaceHigh = Color(0xFF26262D);
  static const Color paper = Color(0xFFF4F1EA);
  static const Color paperDim = Color(0xFFCFC7B8);
  static const Color muted = Color(0xFFA8A399);
  static const Color faint = Color(0xFF8E897F);
  static const Color hairline = Color(0x1AF4F1EA);
  static const Color chipBorder = Color(0x29F4F1EA);
  static const Color fill = Color(0x0FF4F1EA);

  static const Color ember = Color(0xFFF2A65A);
  static const Color emberDeep = Color(0xFF5A2418);
  static const Color error = Color(0xFFFF7A6B);

  static const Color spotify = Color(0xFF1ED760);
  static const Color youtubeMusic = Color(0xFFFF4E45);
  static const Color appleMusic = Color(0xFFFA57C1);

  static Color forPlatform(Platform platform) {
    switch (platform) {
      case Platform.spotify:
        return spotify;
      case Platform.youtubeMusic:
        return youtubeMusic;
      case Platform.appleMusic:
        return appleMusic;
      case Platform.unknown:
        return muted;
    }
  }

  static String platformName(Platform platform) {
    switch (platform) {
      case Platform.spotify:
        return 'Spotify';
      case Platform.youtubeMusic:
        return 'YouTube Music';
      case Platform.appleMusic:
        return 'Apple Music';
      case Platform.unknown:
        return 'Local';
    }
  }

  /// Makes an album-art colour usable as an accent on the ink ground:
  /// keeps its hue, lifts lightness and caps saturation so text and icons
  /// drawn in it stay readable.
  static Color readableAccent(Color source) {
    final hsl = HSLColor.fromColor(source);
    final saturation = hsl.saturation.clamp(0.35, 0.8);
    final lightness = hsl.lightness.clamp(0.62, 0.78);
    return hsl.withSaturation(saturation).withLightness(lightness).toColor();
  }

  /// A deep version of [source] for the glow behind the player.
  static Color glowFrom(Color source) {
    final hsl = HSLColor.fromColor(source);
    return hsl
        .withSaturation(hsl.saturation.clamp(0.3, 0.75))
        .withLightness(hsl.lightness.clamp(0.35, 0.55))
        .toColor();
  }
}
