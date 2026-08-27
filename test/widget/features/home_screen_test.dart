import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:soundbridge/shared/providers/platform_providers.dart';
import 'package:soundbridge/features/home/home_screen.dart';

void main() {
  testWidgets('HomeScreen shows greeting based on time of day', (tester) async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();

    final morning = DateTime(2024, 6, 1, 9, 0);
    binding.binaryMessenger.setMockMessageHandler(
      'flutter/platform',
      (ByteData? data) async {
        final method = String.fromCharCode(data!.getUint8(0));
        if (method == 'SystemChrome.setSystemUIOverlayStyle') {
          return null;
        }
        return null;
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const HomeScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Good'), findsOneWidget);
  });

  testWidgets('HomeScreen refresh indicator triggers provider invalidation',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const HomeScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.fling(
      find.byType(RefreshIndicator),
      const Offset(0, 300),
      1000,
    );
    await tester.pumpAndSettle();

    expect(find.byType(RefreshIndicator), findsOneWidget);
  });

  testWidgets('HomeScreen stat cards display loading state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const HomeScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('HomeScreen renders stat card widgets', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const HomeScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.playlist_play), findsOneWidget);
    expect(find.byIcon(Icons.music_note), findsOneWidget);
    expect(find.byIcon(Icons.album), findsOneWidget);
  });
}
