import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/player/player_screen.dart';

import '../../helpers/test_app.dart';

void main() {
  setUpAll(setUpWidgetTestEnvironment);

  testWidgets('shows placeholders when no track is loaded', (tester) async {
    await pumpScreen(tester, const PlayerScreen(trackId: 'track-1'));

    expect(find.text('NOW PLAYING'), findsOneWidget);
    expect(find.text('Nothing playing'), findsOneWidget);
    expect(find.text('Pick something from your library'), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
    expect(find.text('-0:00'), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
  });

  testWidgets('renders transport and secondary controls', (tester) async {
    await pumpScreen(tester, const PlayerScreen(trackId: 'track-1'));

    for (final icon in [
      Icons.keyboard_arrow_down_rounded,
      Icons.more_horiz_rounded,
      Icons.favorite_border_rounded,
      Icons.play_arrow_rounded,
      Icons.skip_previous_rounded,
      Icons.skip_next_rounded,
      Icons.shuffle_rounded,
      Icons.repeat_rounded,
      Icons.queue_music_rounded,
    ]) {
      expect(find.byIcon(icon), findsOneWidget, reason: '$icon');
    }
    expect(find.byTooltip('Play on several phones'), findsOneWidget);
  });
}
