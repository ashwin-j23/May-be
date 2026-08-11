import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:soundbridge/main.dart';

void main() {
  testWidgets('SoundBridgeApp renders MaterialApp.router', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: SoundBridgeApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(MaterialApp.router), findsOneWidget);
  });

  testWidgets('SoundBridgeApp has correct title', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: SoundBridgeApp(),
      ),
    );
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.title, 'SoundBridge');
  });

  testWidgets('SoundBridgeApp disables debug banner', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: SoundBridgeApp(),
      ),
    );
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.debugShowCheckedModeBanner, false);
  });
}
