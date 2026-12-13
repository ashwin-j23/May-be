import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/player/player_screen.dart';

import '../../helpers/test_app.dart';

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('shows placeholders when no track is loaded', (tester) async {
    await pumpScreen(tester, const PlayerScreen(trackId: 'track-1'));

    expect(find.text('Nothing playing'), findsOneWidget);
    expect(find.text('Pick something from your library'), findsOneWidget);
    expect(find.text('NOW PLAYING'), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
  });

  testWidgets('renders labelled transport and secondary controls',
      (tester) async {
    await pumpScreen(tester, const PlayerScreen(trackId: 'track-1'));

    for (final tip in [
      'Close player',
      'Previous',
      'Play',
      'Next',
      'Shuffle off',
      'Save to library',
    ]) {
      expect(find.byTooltip(tip), findsOneWidget, reason: tip);
    }
    expect(find.byIcon(Icons.repeat_rounded), findsOneWidget);
    expect(find.text('Up next'), findsOneWidget);
  });

  testWidgets('scrolls instead of overflowing on a very short screen',
      (tester) async {
    tester.view.physicalSize = const Size(900, 380);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpScreen(tester, const PlayerScreen(trackId: 'track-1'));

    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsWidgets);
    expect(find.byTooltip('Play'), findsOneWidget);
  });
}
