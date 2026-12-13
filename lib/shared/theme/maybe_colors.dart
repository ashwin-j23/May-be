import 'package:flutter/material.dart';

import '../models/platform.dart';

/// Night Gallery palette: a dark ink ground, warm paper text and one accent.
///
/// While a track plays the accent, glow and (at the Full level) the ground and
/// surfaces are taken from the album art (see AdaptiveThemeNotifier).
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

  /// A near-black ground carrying a trace of [source]'s hue, so the whole
  /// screen leans toward the album art while text stays fully legible.
  static Color tintedInk(Color source,
      {double lightness = 0.065, double maxSaturation = 0.32}) {
    final hsl = HSLColor.fromColor(source);
    return HSLColor.fromAHSL(
            1, hsl.hue, hsl.saturation.clamp(0.0, maxSaturation), lightness)
        .toColor();
  }
}

/// How far the album art is allowed to recolour the app.
enum AdaptiveLevel {
  /// Fixed Night Gallery colours (ember accent on ink).
  off,

  /// Only the accent and the glow follow the album art.
  accent,

  /// Accent, glow, background and surfaces all follow the album art and mood.
  full;

  String get label => switch (this) {
        AdaptiveLevel.off => 'Off',
        AdaptiveLevel.accent => 'Accent',
        AdaptiveLevel.full => 'Full',
      };

  String get description => switch (this) {
        AdaptiveLevel.off => 'Keep the classic ink and ember colours.',
        AdaptiveLevel.accent =>
          'Buttons, sliders and highlights take the album colour.',
        AdaptiveLevel.full =>
          'The whole app is tinted by the album art and the mood of the song.',
      };
}

/// The set of runtime colours the theme is built from.
@immutable
class MaybeTones {
  /// Screen background.
  final Color ground;

  /// Cards, sheets, the mini player.
  final Color surface;

  /// Raised fills such as switch tracks and pressed rows.
  final Color surfaceHigh;

  /// Readable accent for text, icons and active states.
  final Color accent;

  /// Second album colour, used for gradients next to the accent.
  final Color secondary;

  /// Deep colour for the ambient glow behind the player and mini player.
  final Color glow;

  const MaybeTones({
    required this.ground,
    required this.surface,
    required this.surfaceHigh,
    required this.accent,
    required this.secondary,
    required this.glow,
  });

  static const MaybeTones night = MaybeTones(
    ground: MaybeColors.ink,
    surface: MaybeColors.surface,
    surfaceHigh: MaybeColors.surfaceHigh,
    accent: MaybeColors.ember,
    secondary: MaybeColors.emberDeep,
    glow: MaybeColors.ember,
  );

  /// Builds tones from an album palette at the given [level].
  factory MaybeTones.fromAlbum({
    required Color primary,
    required Color secondary,
    required AdaptiveLevel level,
  }) {
    if (level == AdaptiveLevel.off) return night;
    final accent = MaybeColors.readableAccent(primary);
    final second = MaybeColors.readableAccent(secondary);
    final glow = MaybeColors.glowFrom(primary);
    if (level == AdaptiveLevel.accent) {
      return MaybeTones(
        ground: night.ground,
        surface: night.surface,
        surfaceHigh: night.surfaceHigh,
        accent: accent,
        secondary: second,
        glow: glow,
      );
    }
    return MaybeTones(
      ground: MaybeColors.tintedInk(primary),
      surface:
          MaybeColors.tintedInk(primary, lightness: 0.12, maxSaturation: 0.22),
      surfaceHigh:
          MaybeColors.tintedInk(primary, lightness: 0.16, maxSaturation: 0.2),
      accent: accent,
      secondary: second,
      glow: glow,
    );
  }

  static MaybeTones lerp(MaybeTones a, MaybeTones b, double t) => MaybeTones(
        ground: Color.lerp(a.ground, b.ground, t)!,
        surface: Color.lerp(a.surface, b.surface, t)!,
        surfaceHigh: Color.lerp(a.surfaceHigh, b.surfaceHigh, t)!,
        accent: Color.lerp(a.accent, b.accent, t)!,
        secondary: Color.lerp(a.secondary, b.secondary, t)!,
        glow: Color.lerp(a.glow, b.glow, t)!,
      );

  @override
  bool operator ==(Object other) =>
      other is MaybeTones &&
      other.ground == ground &&
      other.surface == surface &&
      other.surfaceHigh == surfaceHigh &&
      other.accent == accent &&
      other.secondary == secondary &&
      other.glow == glow;

  @override
  int get hashCode =>
      Object.hash(ground, surface, surfaceHigh, accent, secondary, glow);
}
