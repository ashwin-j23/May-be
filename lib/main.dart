import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'firebase_options.dart';
import 'shared/router/app_router.dart';
import 'core/audio/audio_factory.dart';
import 'core/theme/adaptive_theme_provider.dart';
import 'core/native/maybe_core.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Rust core (service clients, metadata, mood, colours). Falls back to the
  // Dart code on web or if the native library can't load.
  await MaybeCore.init();

  if (!kIsWeb) {
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterError;
  }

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

    Future.microtask(() {
      AudioFactory.getAudioHandler();
    });

    return MaterialApp.router(
      title: 'May~be',
      debugShowCheckedModeBanner: false,
      theme: theme.currentTheme,
      darkTheme: theme.currentTheme,
      themeMode: ThemeMode.dark,
      // Accent colour fades between tracks (DESIGN_SYSTEM.md, 7.3).
      themeAnimationDuration: const Duration(milliseconds: 800),
      themeAnimationCurve: Curves.easeInOutCubic,
      routerConfig: router,
      scrollBehavior: const NoGlowScrollBehavior(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(
              (MediaQuery.of(context).textScaler.scale(1.0)).clamp(0.8, 1.4),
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
  Widget buildOverscrollIndicator(
      BuildContext context, Widget child, ScrollableDetails details) {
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
