import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/core/theme/visualizer_effect.dart';

void main() {
  group('VisualizerEffect', () {
    testWidgets('VisualizerEffect renders', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: VisualizerEffect(animationSpeed: 1.0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(VisualizerEffect), findsOneWidget);
    });
  });
}
