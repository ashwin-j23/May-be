import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/core/theme/visualizer_effect.dart';

void main() {
  group('VisualizerEffect', () {
    testWidgets('VisualizerEffect renders', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: VisualizerEffect(animationSpeed: 1.0),
            ),
          ),
        ),
      );
      // The effect animates forever, so advance a few frames instead of
      // waiting for it to settle.
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(VisualizerEffect), findsOneWidget);
    });
  });
}
