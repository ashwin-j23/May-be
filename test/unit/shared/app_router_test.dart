import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/shared/router/app_router.dart';

void main() {
  group('AppRouter', () {
    test('appRouter is defined', () {
      expect(appRouter, isNotNull);
    });

    test('appRouter has initial location /', () {
      expect(appRouter.initialLocation, '/');
    });
  });
}
