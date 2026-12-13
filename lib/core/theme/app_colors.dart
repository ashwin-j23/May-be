import 'package:flutter/material.dart';

class AppColors {
  static const Color transparent = Color(0x00000000);

  static Color fromHex(String hex) {
    final buffer = StringBuffer();
    if (hex.length == 6 || hex.length == 7) buffer.write('ff');
    buffer.write(hex.replaceFirst('#', ''));
    return Color(int.parse(buffer.toString(), radix: 16));
  }

  static String toHex(Color color) {
    final int argb = color.value;
    final int r = (argb >> 16) & 0xFF;
    final int g = (argb >> 8) & 0xFF;
    final int b = argb & 0xFF;
    final int a = (argb >> 24) & 0xFF;
    return '#${a.toRadixString(16).padLeft(2, '0')}${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}'
        .toUpperCase();
  }

  static Color withAlpha(Color color, double alpha) {
    return color.withValues(alpha: alpha);
  }

  static Color lerp(Color a, Color b, double t) {
    return Color.lerp(a, b, t)!;
  }
}
