import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/settings/settings_screen.dart';

import '../../helpers/test_app.dart';

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('lists every settings section', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpScreen(tester, const SettingsScreen());

    for (final title in [
      'Settings',
      'Connected Services',
      'Biometric Lock',
      'Playback Quality',
      'Downloads',
      'Privacy',
      'About SoundBridge',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
  });

  testWidgets('reports no connected services when the vault is empty',
      (tester) async {
    await pumpScreen(tester, const SettingsScreen());
    expect(find.text('No services connected'), findsOneWidget);
  });
}
