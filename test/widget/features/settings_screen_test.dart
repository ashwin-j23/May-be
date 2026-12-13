import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/settings/settings_screen.dart';
import 'package:maybe/shared/theme/maybe_colors.dart';

import '../../helpers/test_app.dart';

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('lists every settings section', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpScreen(tester, const SettingsScreen());

    for (final title in [
      'Settings',
      'Adaptive colours',
      'Connected services',
      'Biometric lock',
      'Playback quality',
      'Downloads',
      'Privacy',
      'About May~be',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
  });

  testWidgets('reports no connected services when the vault is empty',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpScreen(tester, const SettingsScreen());

    expect(find.text('No services connected'), findsOneWidget);
  });

  testWidgets('switches the adaptive colour level', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpScreen(tester, const SettingsScreen());

    expect(find.text(AdaptiveLevel.full.description), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.byType(SegmentedButton<AdaptiveLevel>),
        matching: find.text('Accent')));
    await tester.pump();
    expect(find.text(AdaptiveLevel.accent.description), findsOneWidget);
  });
}
