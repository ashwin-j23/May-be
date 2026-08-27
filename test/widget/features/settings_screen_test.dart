import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:soundbridge/features/settings/settings_screen.dart';

void main() {
  testWidgets('SettingsScreen renders service cards', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const SettingsScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Spotify'), findsOneWidget);
    expect(find.text('YouTube Music'), findsOneWidget);
    expect(find.text('Apple Music'), findsOneWidget);
  });

  testWidgets('SettingsScreen shows connect buttons', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const SettingsScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final connectButtons = find.widgetWithText(ElevatedButton, 'Connect');
    expect(connectButtons, findsAtLeastNWidgets(2));
  });

  testWidgets('SettingsScreen renders quality dropdowns', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const SettingsScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Streaming Quality'), findsOneWidget);
    expect(find.text('Download Quality'), findsOneWidget);
  });

  testWidgets('SettingsScreen renders appearance toggles', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const SettingsScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gapless Playback'), findsOneWidget);
    expect(find.text('Crossfade'), findsOneWidget);
    expect(find.text('Visualizer'), findsOneWidget);
  });

  testWidgets('SettingsScreen renders support options', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const SettingsScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Become a Supporter'), findsOneWidget);
    expect(find.text('Become a Patron'), findsOneWidget);
    expect(find.text('GitHub Sponsors'), findsOneWidget);
  });
}
