import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../shared/models/unified.dart';

class AlbumColorExtractor {
  static const _maxColors = 5;
  static const _quantization = 16;
  static const _maxImageSize = 512;
  static const _cacheDuration = Duration(hours: 24);

  static final Map<String, _CachedPalette> _cache = {};

  static Future<ColorPalette> extractFromUrl(String imageUrl) async {
    try {
      final cached = _cache[imageUrl];
      if (cached != null &&
          DateTime.now().difference(cached.timestamp) < _cacheDuration) {
        return cached.palette;
      }

      final response = await http.get(Uri.parse(imageUrl));
      if (response.statusCode != 200) {
        return _defaultPalette();
      }

      final bytes = response.bodyBytes;
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: _maxImageSize,
        targetHeight: _maxImageSize,
      );
      final frame = await codec.getNextFrame();
      final image = frame.image;

      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final pixels = byteData!.buffer.asUint8List();

      final colorMap = <String, int>{};

      for (var i = 0; i < pixels.length; i += 4) {
        final r = (pixels[i] / _quantization).floor() * _quantization;
        final g = (pixels[i + 1] / _quantization).floor() * _quantization;
        final b = (pixels[i + 2] / _quantization).floor() * _quantization;
        final key = '$r,$g,$b';

        colorMap[key] = (colorMap[key] ?? 0) + 1;
      }

      final dominant = colorMap.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      final rawColors = dominant.take(_maxColors).map((e) {
        final parts = e.key.split(',').map(int.parse).toList();
        return Color.fromARGB(255, parts[0], parts[1], parts[2]);
      }).toList();

      final refinedColors = rawColors.map(_refineInHCL).toList();

      final palette = ColorPalette(
        primary: refinedColors[0],
        secondary: refinedColors[1],
        accent: refinedColors[2],
        background: _generateBackground(refinedColors[0]),
        surface: _generateSurface(refinedColors[0]),
      );

      _cache[imageUrl] = _CachedPalette(palette, DateTime.now());

      return palette;
    } catch (e) {
      return _defaultPalette();
    }
  }

  static Color _refineInHCL(Color color) {
    final hsl = HSLColor.fromColor(color);
    final hue = hsl.hue;
    final saturation = hsl.saturation.clamp(0.0, 0.35);
    final lightness = hsl.lightness.clamp(0.15, 0.75);

    return HSLColor.fromAHSL(1.0, hue, saturation, lightness).toColor();
  }

  static Color _generateBackground(Color primary) {
    final hsl = HSLColor.fromColor(primary);
    final targetLightness = hsl.lightness > 0.5 ? 0.96 : 0.08;
    return hsl.withLightness(targetLightness).toColor();
  }

  static Color _generateSurface(Color primary) {
    final hsl = HSLColor.fromColor(primary);
    final targetLightness = hsl.lightness > 0.5 ? 0.94 : 0.12;
    return hsl.withLightness(targetLightness).toColor();
  }

  static ColorPalette _defaultPalette() {
    return const ColorPalette(
      primary: Color(0xFF1DB954),
      secondary: Color(0xFF191414),
      accent: Color(0xFF1ED760),
      background: Color(0xFFFAFAFA),
      surface: Color(0xFFFFFFFF),
    );
  }
}

class _CachedPalette {
  final ColorPalette palette;
  final DateTime timestamp;

  _CachedPalette(this.palette, this.timestamp);
}
