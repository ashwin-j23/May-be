import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../shared/models/unified.dart';

class AlbumColorExtractor {
  static const _maxColors = 5;
  static const _quantization = 16;

  static Future<ColorPalette> extractFromUrl(String imageUrl) async {
    try {
      final response = await http.get(Uri.parse(imageUrl));
      if (response.statusCode != 200) {
        return _defaultPalette();
      }

      final bytes = response.bodyBytes;
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;

      final scale = 100.0 / (image.width > image.height ? image.width : image.height);
      final thumb = await ui.Image.thumbnail(image, width: (image.width * scale).round());

      final byteData = await thumb.toByteData(format: ui.ImageByteFormat.rawRgba);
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

      final colors = dominant.take(_maxColors).map((e) {
        final parts = e.key.split(',').map(int.parse).toList();
        return Color.fromARGB(255, parts[0], parts[1], parts[2]);
      }).toList();

      return ColorPalette(
        primary: colors[0],
        secondary: colors[1],
        accent: colors[2],
        background: _generateBackground(colors[0]),
        surface: _generateSurface(colors[0]),
      );
    } catch (e) {
      return _defaultPalette();
    }
  }

  static Color _generateBackground(Color primary) {
    final hsl = HSLColor.fromColor(primary);
    return hsl.withLightness(
      (hsl.lightness - 0.5).clamp(0.05, 0.3)
    ).toColor();
  }

  static Color _generateSurface(Color primary) {
    final hsl = HSLColor.fromColor(primary);
    return hsl.withLightness(
      (hsl.lightness + 0.1).clamp(0.1, 0.4)
    ).toColor();
  }

  static ColorPalette _defaultPalette() {
    return const ColorPalette(
      primary: Colors.blue,
      secondary: Colors.purple,
      accent: Colors.pink,
      background: Color(0xFFF5F5F5),
      surface: Colors.white,
    );
  }
}