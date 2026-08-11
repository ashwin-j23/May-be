import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:audio_service/audio_service.dart';
import 'shared/router/app_router.dart';
import 'core/audio/audio_factory.dart';
import 'core/theme/adaptive_theme_provider.dart';
import 'features/splash/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await AudioFactory.getAudioHandler();

  runApp(
    const ProviderScope(
      child: SoundBridgeApp(),
    ),
  );
}

class SoundBridgeApp extends ConsumerWidget {
  const SoundBridgeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    final theme = ref.watch(adaptiveThemeProvider).currentTheme;

    return MaterialApp.router(
      title: 'SoundBridge',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: theme.primaryColor,
          brightness: Brightness.light,
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: SlidePageTransition(),
            TargetPlatform.iOS: SlidePageTransition(),
          },
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: theme.primaryColor,
          brightness: Brightness.dark,
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: SlidePageTransition(),
            TargetPlatform.iOS: SlidePageTransition(),
          },
        ),
      ),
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
  Widget buildViewportChrome(BuildContext context, Widget child, AxisDirection axisDirection) {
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
