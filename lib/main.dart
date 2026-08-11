import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:audio_service/audio_service.dart';
import 'shared/router/app_router.dart';
import 'core/audio/audio_factory.dart';
import 'core/theme/adaptive_theme_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize audio service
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
      theme: theme,
      routerConfig: router,
    );
  }
}

final goRouterProvider = Provider<GoRouter>((ref) {
  // This will be initialized in app_router.dart
  return appRouter;
});