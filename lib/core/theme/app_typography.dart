import 'package:flutter/material.dart';

class AppTypography {
  static const String _primaryFont = 'Inter';
  static const String _displayFont = 'Instrument Serif';
  static const String _monoFont = 'JetBrains Mono';

  static const TextTheme textTheme = TextTheme(
    displayLarge: TextStyle(
      fontFamily: _displayFont,
      fontSize: 57,
      fontWeight: FontWeight.w700,
      height: 64 / 57,
      letterSpacing: -0.25,
    ),
    displayMedium: TextStyle(
      fontFamily: _displayFont,
      fontSize: 45,
      fontWeight: FontWeight.w700,
      height: 52 / 45,
      letterSpacing: -0.25,
    ),
    displaySmall: TextStyle(
      fontFamily: _displayFont,
      fontSize: 36,
      fontWeight: FontWeight.w700,
      height: 44 / 36,
      letterSpacing: -0.25,
    ),
    headlineLarge: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 32,
      fontWeight: FontWeight.w600,
      height: 40 / 32,
    ),
    headlineMedium: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 28,
      fontWeight: FontWeight.w600,
      height: 36 / 28,
    ),
    headlineSmall: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 24,
      fontWeight: FontWeight.w600,
      height: 32 / 24,
    ),
    titleLarge: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 22,
      fontWeight: FontWeight.w600,
      height: 28 / 22,
    ),
    titleMedium: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 18,
      fontWeight: FontWeight.w500,
      height: 24 / 18,
    ),
    titleSmall: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 16,
      fontWeight: FontWeight.w500,
      height: 22 / 16,
    ),
    bodyLarge: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 24 / 16,
    ),
    bodyMedium: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 20 / 14,
    ),
    bodySmall: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 16 / 12,
    ),
    labelLarge: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 20 / 14,
    ),
    labelMedium: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 16 / 12,
    ),
    labelSmall: TextStyle(
      fontFamily: _primaryFont,
      fontSize: 10,
      fontWeight: FontWeight.w500,
      height: 14 / 10,
    ),
  );

  static const TextStyle mono = TextStyle(
    fontFamily: _monoFont,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 16 / 12,
  );
}

extension TypographyExtension on BuildContext {
  TextTheme get textTheme => Theme.of(this).textTheme;
}
