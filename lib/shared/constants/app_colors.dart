import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF1DB954);
  static const Color primaryDark = Color(0xFF1AA34A);
  static const Color secondary = Color(0xFF1ED760);
  static const Color accent = Color(0xFF535353);
  static const Color background = Color(0xFF121212);
  static const Color surface = Color(0xFF1E1E1E);
  static const Color surfaceVariant = Color(0xFF282828);
  static const Color error = Color(0xFFE22134);
  static const Color onPrimary = Colors.white;
  static const Color onBackground = Colors.white;
  static const Color onSurface = Colors.white;
  static const Color onSurfaceVariant = Color(0xFFB3B3B3);

  static const Color lightBackground = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFF5F5F5);
  static const Color lightSurfaceVariant = Color(0xFFE0E0E0);
  static const Color lightOnSurface = Color(0xFF121212);
  static const Color lightOnSurfaceVariant = Color(0xFF666666);

  static ColorScheme get darkColorScheme => const ColorScheme.dark(
        primary: primary,
        primaryContainer: Color(0xFF2E2E2E),
        secondary: secondary,
        surface: surface,
        error: error,
        onPrimary: onPrimary,
        onSecondary: onPrimary,
        onSurface: onSurface,
        onSurfaceVariant: onSurfaceVariant,
        outline: accent,
      );

  static ColorScheme get lightColorScheme => const ColorScheme.light(
        primary: primary,
        primaryContainer: Color(0xFFE8F5E9),
        secondary: secondary,
        surface: lightSurface,
        error: error,
        onPrimary: onPrimary,
        onSecondary: Colors.black,
        onSurface: lightOnSurface,
        onSurfaceVariant: lightOnSurfaceVariant,
        outline: accent,
      );
}
