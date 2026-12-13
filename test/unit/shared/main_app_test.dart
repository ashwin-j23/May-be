import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/main.dart';
import 'package:maybe/shared/router/app_router.dart';

void main() {
  group('goRouterProvider', () {
    test('exposes the app router', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(goRouterProvider), same(appRouter));
    });
  });

  group('NoGlowScrollBehavior', () {
    const behavior = NoGlowScrollBehavior();

    test('allows dragging with touch, mouse and stylus', () {
      expect(
        behavior.dragDevices,
        containsAll(<PointerDeviceKind>[
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
        ]),
      );
    });

    testWidgets('returns the child without an overscroll glow', (tester) async {
      late Widget built;
      const child = SizedBox(key: Key('child'));
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            built = behavior.buildOverscrollIndicator(
              context,
              child,
              ScrollableDetails(
                direction: AxisDirection.down,
                controller: ScrollController(),
              ),
            );
            return const SizedBox();
          },
        ),
      );
      expect(identical(built, child), isTrue);
    });
  });
}
