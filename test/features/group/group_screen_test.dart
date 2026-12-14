import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/group/group_controller.dart';
import 'package:maybe/features/group/group_screen.dart';
import 'package:maybe/shared/providers/player_providers.dart';
import 'package:maybe/shared/theme/app_theme.dart';

import 'group_controller_test.dart'
    show FakeApi, FakeEngine, FakeTransport, session, track;

/// Loads the bundled fonts so screenshots look like the app.
Future<void> _loadFonts() async {
  final families = {
    'Inter': ['Inter-Regular', 'Inter-Medium', 'Inter-SemiBold', 'Inter-Bold'],
    'Instrument Serif': ['InstrumentSerif-Regular'],
    'JetBrains Mono': ['JetBrainsMono-Regular', 'JetBrainsMono-Medium'],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final file in entry.value) {
      final f = File('assets/fonts/$file.ttf');
      if (f.existsSync())
        loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await loader.load();
  }
  // Material icons ship with the Flutter SDK, not the app.
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  final icons = File(
      '$flutterRoot/bin/cache/dart-sdk/bin/resources/devtools/assets/fonts/MaterialIcons-Regular.otf');
  if (flutterRoot != null && icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await loader.load();
  }
}

void main() {
  final shots = Platform.environment['GROUP_SHOTS'] != null;

  late FakeTransport transport;
  late int now;

  Widget app() {
    transport = FakeTransport();
    now = 5000000;
    return ProviderScope(
      overrides: [
        groupDepsProvider.overrideWithValue(GroupDeps(
          api: FakeApi(),
          transport: () => transport,
          engine: FakeEngine(),
          now: () => now,
        )),
        audioHandlerProvider.overrideWith((ref) => Future.error('none')),
        queueProvider.overrideWith((ref) => const Stream.empty()),
        queueIndexProvider.overrideWith((ref) => const Stream.empty()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.night(),
        home: const GroupScreen(),
      ),
    );
  }

  Future<void> size(WidgetTester tester, double height) async {
    tester.view.physicalSize = Size(390 * 3, height * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('start screen offers start and join', (tester) async {
    if (shots) await tester.runAsync(_loadFonts);
    await size(tester, 1100);
    await tester.pumpWidget(app());
    expect(find.text('Start a session'), findsOneWidget);
    expect(find.text('Join'), findsOneWidget);
    if (shots) {
      await expectLater(
          find.byType(GroupScreen), matchesGoldenFile('shots/group_start.png'));
    }
  });

  testWidgets('session screen shows the code, the room and host controls',
      (tester) async {
    if (shots) await tester.runAsync(_loadFonts);
    await size(tester, 1900);
    await tester.pumpWidget(app());
    await tester.tap(find.text('Start a session'));
    await tester.pump();
    final s = session(
        status: 'playing', playing: true, anchor: now - 64000, epoch: 3);
    s['members'] = [
      {
        'id': 'me',
        'name': 'Aj\'s Pixel',
        'role': 'left',
        'volume': 1,
        'zone': 'Main',
        'isHost': true,
        'connected': true,
        'syncErrorMs': 4
      },
      {
        'id': 'b',
        'name': 'Priya\'s iPhone',
        'role': 'right',
        'volume': 1,
        'zone': 'Main',
        'isHost': false,
        'connected': true,
        'syncErrorMs': -7
      },
      {
        'id': 'c',
        'name': 'Rahul',
        'role': 'bass',
        'volume': 0.8,
        'zone': 'Main',
        'isHost': false,
        'connected': true,
        'syncErrorMs': 38
      },
      {
        'id': 'd',
        'name': 'Old tablet',
        'role': 'stereo',
        'volume': 1,
        'zone': 'Main',
        'isHost': false,
        'connected': false
      },
    ];
    s['queue'] = [
      track,
      {...track, 'id': 't2', 'title': 'Saltwater', 'artist': 'Low Tide'},
      {...track, 'id': 't3', 'title': 'Glass Hours', 'artist': 'Mira Vale'},
    ];
    transport.serverSays({
      'type': 'welcome',
      'memberId': 'me',
      'resumeToken': 'r',
      'serverTime': now,
      'session': s,
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('K7M 2PQ'), findsOneWidget);
    expect(find.text('Night Drive'), findsWidgets);
    expect(find.text('PLAYING ON ALL PHONES'), findsOneWidget);
    expect(find.byTooltip('Pause everyone'), findsOneWidget);
    expect(find.text('Auto arrange'), findsOneWidget);
    expect(find.textContaining('Priya'), findsOneWidget);
    if (shots) {
      await expectLater(find.byType(GroupScreen),
          matchesGoldenFile('shots/group_session.png'));
    }

    // Leave cleanly so timers stop.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
