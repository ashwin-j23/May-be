import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maybe/shared/router/app_router.dart';

void main() {
  group('appRouter', () {
    test('starts at the home route', () {
      expect(
        appRouter.routeInformationProvider.value.uri.toString(),
        '/',
      );
    });

    test('registers the shell tabs and the player route', () {
      final paths = <String>[];
      void collect(List<RouteBase> routes) {
        for (final r in routes) {
          if (r is GoRoute) paths.add(r.path);
          collect(r.routes);
        }
      }

      collect(appRouter.configuration.routes);
      expect(
        paths,
        containsAll(<String>[
          '/',
          '/library',
          '/search',
          '/settings',
          'account',
          'services',
          'playback-quality',
          'notifications',
          'privacy',
          'about',
          '/player/:trackId',
        ]),
      );
    });
  });
}
