import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/player/player_screen.dart';

import '../../helpers/test_app.dart';

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('shows placeholders when no track is loaded', (tester) async {
    await pumpScreen(tester, const PlayerScreen(trackId: 'track-1'));

    expect(find.text('Unknown Track'), findsOneWidget);
    expect(find.text('Unknown Artist'), findsOneWidget);
    expect(find.text('Unknown Album'), findsOneWidget);
    expect(find.text('00:00'), findsNWidgets(2));
  });

  testWidgets('renders transport and secondary controls', (tester) async {
    await pumpScreen(tester, const PlayerScreen(trackId: 'track-1'));

    for (final icon in [
      Icons.arrow_back,
      Icons.play_arrow,
      Icons.skip_previous,
      Icons.skip_next,
      Icons.shuffle,
      Icons.repeat,
    ]) {
      expect(find.byIcon(icon), findsOneWidget, reason: '$icon');
    }
  });
}
