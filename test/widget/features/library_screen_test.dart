import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:soundbridge/features/library/library_screen.dart';

void main() {
  testWidgets('LibraryScreen renders tab bar', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const LibraryScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Playlists'), findsOneWidget);
    expect(find.text('Tracks'), findsOneWidget);
    expect(find.text('Albums'), findsOneWidget);
    expect(find.text('Artists'), findsOneWidget);
  });

  testWidgets('LibraryScreen shows empty states when no data', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const LibraryScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No playlists found'), findsOneWidget);
    expect(find.text('No saved tracks'), findsOneWidget);
    expect(find.text('No saved albums'), findsOneWidget);
    expect(find.text('No followed artists'), findsOneWidget);
  });

  testWidgets('LibraryScreen shows filter icon', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: const LibraryScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.filter_list), findsOneWidget);
  });
}
