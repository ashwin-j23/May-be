import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/theme/adaptive_theme_provider.dart';

void main() {
  group('AdaptiveThemeNotifier', () {
    test('can be instantiated', () {
      final notifier = AdaptiveThemeNotifier();
      expect(notifier, isA<AdaptiveThemeNotifier>());
    });

    test('currentTheme getter returns theme', () {
      final notifier = AdaptiveThemeNotifier();
      expect(notifier.currentTheme, isA<ThemeData>());
    });

    test('resetToDefault sets default theme', () {
      final notifier = AdaptiveThemeNotifier();
      notifier.resetToDefault();
      expect(notifier.currentTheme, isA<ThemeData>());
    });
  });
}
