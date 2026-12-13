import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/theme/adaptive_theme_provider.dart';
import 'package:maybe/core/theme/album_color_extractor.dart';
import 'package:maybe/shared/models/audio_features.dart';
import 'package:maybe/shared/models/mood.dart';
import 'package:maybe/shared/models/platform.dart';
import 'package:maybe/shared/models/unified.dart';
import 'package:maybe/shared/theme/maybe_colors.dart';

class _MemoryStore implements AdaptivePrefsStore {
  String? value;
  _MemoryStore([this.value]);
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
}

Uint8List _pixels(List<(int, int, int, int)> runs) {
  final out = <int>[];
  for (final (r, g, b, n) in runs) {
    for (var i = 0; i < n; i++) {
      out.addAll([r, g, b, 255]);
    }
  }
  return Uint8List.fromList(out);
}

UnifiedTrack _track(String cover, ColorPalette palette,
        {AudioFeatures? features}) =>
    UnifiedTrack(
      id: cover,
      sourceId: cover,
      platform: Platform.spotify,
      title: 'Song',
      artists: const [
        UnifiedArtist(
            id: 'a', sourceId: 'a', platform: Platform.spotify, name: 'Artist')
      ],
      album: UnifiedAlbum(
        id: 'al-$cover',
        sourceId: 'al',
        platform: Platform.spotify,
        title: 'Album',
        coverUrl: cover,
        releaseDate: DateTime(2026),
      ),
      durationMs: 200000,
      lastPlayed: DateTime(2026),
      colorPalette: palette,
      audioFeatures: features,
    );

const _bluePalette = ColorPalette(
  primary: Color(0xFF2B4CC9),
  secondary: Color(0xFFC94B2B),
  accent: Color(0xFF2BC9A0),
  background: Color(0xFF0B0E1A),
  surface: Color(0xFF151A2C),
);

void main() {
  group('AlbumColorExtractor.dominantColors', () {
    test('prefers a vivid colour over a larger near-black area', () {
      final colors = AlbumColorExtractor.dominantColors(_pixels([
        (5, 5, 5, 600), // mostly black cover
        (220, 40, 40, 200), // red title
        (40, 80, 220, 100), // blue detail
      ]));
      expect(colors, isNotEmpty);
      final first = HSLColor.fromColor(Color(colors.first));
      expect(first.hue, closeTo(0, 15), reason: 'red should rank first');
      expect(colors.length, 3);
    });

    test('drops near-duplicate shades', () {
      final colors = AlbumColorExtractor.dominantColors(_pixels([
        (200, 40, 40, 300),
        (210, 45, 45, 300),
        (40, 200, 90, 100),
      ]));
      expect(colors.length, 2);
    });

    test('ignores transparent pixels and copes with an empty image', () {
      expect(AlbumColorExtractor.dominantColors(Uint8List(0)), isEmpty);
      final clear = Uint8List.fromList([255, 0, 0, 0, 255, 0, 0, 0]);
      expect(AlbumColorExtractor.dominantColors(clear), isEmpty);
    });
  });

  group('AlbumColorExtractor.paletteFrom', () {
    test('a single-colour cover still yields three distinct roles', () {
      final p = AlbumColorExtractor.paletteFrom(const [Color(0xFF3355CC)]);
      expect(p.primary, isNot(p.secondary));
      expect(p.secondary, isNot(p.accent));
      expect(p.background.computeLuminance(), lessThan(0.02));
    });
  });

  group('MaybeTones.fromAlbum', () {
    const primary = Color(0xFF2B4CC9);
    const secondary = Color(0xFFC94B2B);

    test('off keeps the fixed Night Gallery tones', () {
      expect(
          MaybeTones.fromAlbum(
              primary: primary, secondary: secondary, level: AdaptiveLevel.off),
          MaybeTones.night);
    });

    test('accent recolours only accent and glow', () {
      final t = MaybeTones.fromAlbum(
          primary: primary, secondary: secondary, level: AdaptiveLevel.accent);
      expect(t.ground, MaybeColors.ink);
      expect(t.surface, MaybeColors.surface);
      expect(t.accent, isNot(MaybeColors.ember));
    });

    test('full tints the ground but keeps it dark enough for paper text', () {
      final t = MaybeTones.fromAlbum(
          primary: primary, secondary: secondary, level: AdaptiveLevel.full);
      expect(t.ground, isNot(MaybeColors.ink));
      expect(HSLColor.fromColor(t.ground).hue,
          closeTo(HSLColor.fromColor(primary).hue, 2));
      expect(t.ground.computeLuminance(), lessThan(0.02));
      expect(t.surface.computeLuminance(), lessThan(0.05));
      // Paper text on the tinted ground stays well above WCAG AA (4.5:1).
      final contrast = (MaybeColors.paper.computeLuminance() + 0.05) /
          (t.ground.computeLuminance() + 0.05);
      expect(contrast, greaterThan(12));
    });
  });

  group('AdaptiveThemeNotifier', () {
    test('restores the saved level', () async {
      final engine = AdaptiveThemeNotifier(store: _MemoryStore('accent'));
      await engine.loadLevel();
      expect(engine.level, AdaptiveLevel.accent);
    });

    test('applies a track palette and saves level changes', () async {
      final store = _MemoryStore();
      final engine = AdaptiveThemeNotifier(store: store);
      await engine.applyTrackTheme(_track('cover-1', _bluePalette));

      expect(engine.level, AdaptiveLevel.full);
      expect(
          engine.currentTheme.scaffoldBackgroundColor, isNot(MaybeColors.ink));
      expect(engine.currentTheme.colorScheme.primary, engine.accentColor);

      await engine.setLevel(AdaptiveLevel.off);
      expect(store.value, 'off');
      expect(engine.tones, MaybeTones.night);
      expect(engine.currentTheme.scaffoldBackgroundColor, MaybeColors.ink);

      await engine.setLevel(AdaptiveLevel.accent);
      expect(engine.currentTheme.scaffoldBackgroundColor, MaybeColors.ink);
      expect(engine.accentColor, isNot(MaybeColors.ember));
    });

    test('updates the mood when the next track shares the cover', () async {
      final engine = AdaptiveThemeNotifier();
      await engine.applyTrackTheme(_track('same', _bluePalette,
          features: const AudioFeatures(
              danceability: 0.8,
              energy: 0.9,
              valence: 0.8,
              acousticness: 0.1,
              tempo: 140)));
      expect(engine.currentMood, MoodTag.energetic);

      await engine.applyTrackTheme(_track('same', _bluePalette,
          features: const AudioFeatures(
              danceability: 0.2,
              energy: 0.1,
              valence: 0.2,
              acousticness: 0.9,
              tempo: 80)));
      expect(engine.currentMood, MoodTag.sad);
    });

    test('reset returns to ember on ink', () async {
      final engine = AdaptiveThemeNotifier();
      await engine.applyTrackTheme(_track('cover-2', _bluePalette));
      engine.resetToDefault();
      expect(engine.accentColor, MaybeColors.ember);
      expect(engine.currentTheme.scaffoldBackgroundColor, MaybeColors.ink);
    });
  });
}
