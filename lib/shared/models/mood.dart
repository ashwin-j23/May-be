import 'package:flutter/material.dart';

enum MoodTag { happy, sad, energetic, calm, dark, romantic, chill }

class MoodThemeConfig {
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color background;
  final double animationSpeed;
  final BlurStyle blurStyle;

  const MoodThemeConfig({
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.background,
    required this.animationSpeed,
    this.blurStyle = BlurStyle.normal,
  });

  static const Map<MoodTag, MoodThemeConfig> presets = {
    MoodTag.happy: MoodThemeConfig(
      primary: Color(0xFFFFD93D),
      secondary: Color(0xFFFF6B6B),
      accent: Color(0xFFFFE66D),
      background: Color(0xFFFFF9E6),
      animationSpeed: 1.2,
    ),
    MoodTag.sad: MoodThemeConfig(
      primary: Color(0xFF6C5B7B),
      secondary: Color(0xFF355C7D),
      accent: Color(0xFFA8A4CE),
      background: Color(0xFF1A1A2E),
      animationSpeed: 0.8,
    ),
    MoodTag.energetic: MoodThemeConfig(
      primary: Color(0xFFFF006E),
      secondary: Color(0xFFFB5607),
      accent: Color(0xFFFFBE0B),
      background: Color(0xFF2D00F7),
      animationSpeed: 1.5,
    ),
    MoodTag.calm: MoodThemeConfig(
      primary: Color(0xFF57A773),
      secondary: Color(0xFF38B000),
      accent: Color(0xFF70E000),
      background: Color(0xFFE8F5E9),
      animationSpeed: 0.7,
    ),
    MoodTag.dark: MoodThemeConfig(
      primary: Color(0xFF7400B8),
      secondary: Color(0xFF6930C3),
      accent: Color(0xFF5390D9),
      background: Color(0xFF10002B),
      animationSpeed: 0.9,
      blurStyle: BlurStyle.outer,
    ),
    MoodTag.chill: MoodThemeConfig(
      primary: Color(0xFF4895EF),
      secondary: Color(0xFF4CC9F0),
      accent: Color(0xFF90E0EF),
      background: Color(0xFFF8F9FA),
      animationSpeed: 1.0,
    ),
    MoodTag.romantic: MoodThemeConfig(
      primary: Color(0xFFFF6B9D),
      secondary: Color(0xFFFF9F1C),
      accent: Color(0xFFFFC8DD),
      background: Color(0xFFFFF0F5),
      animationSpeed: 0.9,
    ),
  };
}
