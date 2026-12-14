import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../shared/models/unified.dart';
import '../../src/rust/api/services.dart' as rs;
import '../native/convert.dart';
import '../native/maybe_core.dart';

class AlbumColorExtractor {
  static const _maxColors = 5;
  static const _quantization = 16;
  static const _maxImageSize = 160;
  static const _cacheDuration = Duration(hours: 24);

  static final Map<String, _CachedPalette> _cache = {};

  static Future<ColorPalette> extractFromUrl(String imageUrl) async {
    if (imageUrl.isEmpty) return _defaultPalette();
    try {
      final cached = _cache[imageUrl];
      if (cached != null &&
          DateTime.now().difference(cached.timestamp) < _cacheDuration) {
        return cached.palette;
      }

      // Native: download, decode and rank colours in the Rust core
      // (`rust/src/core/color.rs`), off the UI isolate.
      if (MaybeCore.isReady) {
        final rustPalette = await rs.paletteFromUrl(url: imageUrl);
        if (rustPalette == null) return _defaultPalette();
        final palette = RustConvert.paletteFrom(rustPalette);
        _cache[imageUrl] = _CachedPalette(palette, DateTime.now());
        return palette;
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
      image.dispose();
      if (byteData == null) return _defaultPalette();

      // Counting pixels is the slow part, so it runs off the UI isolate.
      final argb = await compute(dominantColors, byteData.buffer.asUint8List());
      final palette = paletteFrom(argb.map(Color.new).toList());

      _cache[imageUrl] = _CachedPalette(palette, DateTime.now());

      return palette;
    } catch (e) {
      return _defaultPalette();
    }
  }

  /// Builds the five-role palette from colours ranked best first.
  @visibleForTesting
  static ColorPalette paletteFrom(List<Color> ranked) {
    if (ranked.isEmpty) return _defaultPalette();
    final colors = ranked.map(_refineInHCL).toList();
    final primary = colors[0];
    // Too few distinct colours (a mono cover): derive the others by
    // rotating the hue so gradients and the visualizer still have contrast.
    final base = HSLColor.fromColor(primary);
    final secondary = colors.length > 1
        ? colors[1]
        : base.withHue((base.hue + 32) % 360).toColor();
    final accent = colors.length > 2
        ? colors[2]
        : base.withHue((base.hue + 330) % 360).toColor();
    return ColorPalette(
      primary: primary,
      secondary: secondary,
      accent: accent,
      background: _generateBackground(primary),
      surface: _generateSurface(primary),
    );
  }

  /// Quantizes raw RGBA pixels to [_quantization] levels per channel and
  /// returns up to [_maxColors] distinct colours (as ARGB ints), ranked by
  /// how much of the cover they cover weighted by how vivid they are.
  /// Near-black and near-white are only used when nothing else exists.
  @visibleForTesting
  static List<int> dominantColors(Uint8List pixels) {
    final counts = <int, int>{};
    for (var i = 0; i + 3 < pixels.length; i += 4) {
      if (pixels[i + 3] < 128) continue; // transparent
      final r = pixels[i] ~/ _quantization * _quantization;
      final g = pixels[i + 1] ~/ _quantization * _quantization;
      final b = pixels[i + 2] ~/ _quantization * _quantization;
      final key = (r << 16) | (g << 8) | b;
      counts[key] = (counts[key] ?? 0) + 1;
    }
    if (counts.isEmpty) return const [];

    final scored = <(int, double, HSLColor)>[];
    final fallback = <(int, double, HSLColor)>[];
    for (final e in counts.entries) {
      final argb = 0xFF000000 | e.key;
      final hsl = HSLColor.fromColor(Color(argb));
      final extreme = hsl.lightness < 0.1 || hsl.lightness > 0.92;
      final score = e.value * (0.25 + hsl.saturation);
      (extreme ? fallback : scored).add((argb, score, hsl));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    fallback.sort((a, b) => b.$2.compareTo(a.$2));

    final picked = <(int, double, HSLColor)>[];
    for (final c in [...scored, ...fallback]) {
      final distinct = picked.every((p) {
        final dh = (p.$3.hue - c.$3.hue).abs();
        final hueGap = dh > 180 ? 360 - dh : dh;
        final greyish = p.$3.saturation < 0.12 || c.$3.saturation < 0.12;
        return (greyish ? false : hueGap > 18) ||
            (p.$3.lightness - c.$3.lightness).abs() > 0.18;
      });
      if (distinct) picked.add(c);
      if (picked.length == _maxColors) break;
    }
    return [for (final p in picked) p.$1];
  }

  static Color _refineInHCL(Color color) {
    final hsl = HSLColor.fromColor(color);
    final saturation = hsl.saturation.clamp(0.0, 0.6);
    final lightness = hsl.lightness.clamp(0.18, 0.75);
    return HSLColor.fromAHSL(1.0, hsl.hue, saturation, lightness).toColor();
  }

  static Color _generateBackground(Color primary) {
    final hsl = HSLColor.fromColor(primary);
    return hsl
        .withLightness(0.07)
        .withSaturation(hsl.saturation.clamp(0.0, 0.3))
        .toColor();
  }

  static Color _generateSurface(Color primary) {
    final hsl = HSLColor.fromColor(primary);
    return hsl
        .withLightness(0.12)
        .withSaturation(hsl.saturation.clamp(0.0, 0.22))
        .toColor();
  }

  /// Night Gallery ember, used when there is no cover or it cannot be read.
  static ColorPalette _defaultPalette() {
    return const ColorPalette(
      primary: Color(0xFFF2A65A),
      secondary: Color(0xFF5A2418),
      accent: Color(0xFFF2A65A),
      background: Color(0xFF0E0E11),
      surface: Color(0xFF1B1B21),
    );
  }
}

class _CachedPalette {
  final ColorPalette palette;
  final DateTime timestamp;

  _CachedPalette(this.palette, this.timestamp);
}
