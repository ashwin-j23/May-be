import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'shared/router/app_router.dart';
import 'core/audio/audio_factory.dart';
import 'core/theme/adaptive_theme_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await AudioFactory.getAudioHandler();

  runApp(
    const ProviderScope(
      child: MayBeApp(),
    ),
  );
}

class MayBeApp extends ConsumerWidget {
  const MayBeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    final theme = ref.watch(adaptiveThemeProvider);

    return MaterialApp.router(
      title: 'May~be',
      debugShowCheckedModeBanner: false,
      theme: theme.currentTheme,
      darkTheme: theme.currentTheme,
      routerConfig: router,
      scrollBehavior: const NoGlowScrollBehavior(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(
              (MediaQuery.of(context).textScaleFactor).clamp(0.8, 1.4),
            ),
          ),
          child: child!,
        );
      },
    );
  }
}

class NoGlowScrollBehavior extends MaterialScrollBehavior {
  const NoGlowScrollBehavior();

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };
}

final goRouterProvider = Provider<GoRouter>((ref) {
  return appRouter;
});