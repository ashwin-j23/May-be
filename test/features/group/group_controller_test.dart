import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/group/data/group_api.dart';
import 'package:maybe/features/group/engine/group_audio_engine.dart';
import 'package:maybe/features/group/group_controller.dart';
import 'package:maybe/features/group/models/group_models.dart';
import 'package:maybe/features/group/sync/role_mix.dart';
import 'package:maybe/shared/models/unified.dart';
import 'package:maybe/shared/providers/player_providers.dart';

class FakeApi extends GroupApi {
  FakeApi() : super(baseUri: Uri.parse('https://api.test'));

  @override
  Future<CreatedSession> create() async => const CreatedSession(
      'K7M2PQ', 'host-token', 'https://maybe.app/g/K7M2PQ');

  @override
  Future<SessionInfo> lookup(String code) async {
    if (code != 'K7M2PQ')
      throw const GroupApiException('not_found', 'No session');
    return const SessionInfo('K7M2PQ', 1, false, null);
  }
}

class FakeTransport implements GroupTransport {
  final sent = <Map<String, dynamic>>[];
  final controller = StreamController<Map<String, dynamic>>();

  @override
  Future<Stream<Map<String, dynamic>>> connect(Uri uri) async =>
      controller.stream;

  @override
  void send(Map<String, dynamic> message) => sent.add(message);

  @override
  Future<void> close() async {}

  void serverSays(Map<String, dynamic> m) => controller.add(m);
}

/// Engine whose clock is driven by [advance].
class FakeEngine implements GroupAudioEngine {
  String? _id;
  bool playing = false;
  double pos = 0;
  double rate = 1;
  RoleMix? mix;
  final seeks = <int>[];
  int starts = 0;

  /// The device's audio clock is 0.2 % fast, like real hardware can be.
  final double skew = 1.002;

  void advance(int ms) {
    if (playing) pos += ms * rate * skew;
  }

  @override
  Future<void> init() async {}
  @override
  Future<void> load(GroupTrack track) async => _id = track.id;
  @override
  String? get loadedTrackId => _id;
  @override
  void start(int positionMs) {
    pos = positionMs.toDouble();
    playing = true;
    starts++;
  }

  @override
  void pause() => playing = false;
  @override
  void seek(int positionMs) {
    seeks.add(positionMs);
    pos = positionMs.toDouble();
  }

  @override
  bool get isPlaying => playing;
  @override
  int get positionMs => pos.round();
  @override
  void setRate(double r) => rate = r;
  @override
  void applyMix(RoleMix m) => mix = m;
  @override
  Future<void> unload() async => _id = null;
  @override
  Future<void> dispose() async {}
}

const track = {
  'id': 't1',
  'title': 'Night Drive',
  'artist': 'Artist',
  'durationMs': 200000,
  'streamUrl': 'https://cdn.test/t1.mp3',
};

Map<String, dynamic> session({
  required String status,
  required bool playing,
  required int anchor,
  int position = 0,
  int epoch = 1,
  String role = 'stereo',
  List<Map<String, dynamic>> queue = const [track],
}) =>
    {
      'code': 'K7M2PQ',
      'hostId': 'me',
      'queue': queue,
      'playback': {
        'status': status,
        'trackIndex': 0,
        'positionMs': position,
        'anchorServerMs': anchor,
        'playing': playing,
        'epoch': epoch,
      },
      'members': [
        {
          'id': 'me',
          'name': 'Me',
          'role': role,
          'volume': 1,
          'zone': 'Main',
          'isHost': true,
          'connected': true
        },
      ],
      'zones': [
        {'name': 'Main', 'volume': 1, 'delayMs': 0},
      ],
    };

void main() {
  late int localNow;
  late FakeTransport transport;
  late FakeEngine engine;
  late ProviderContainer container;

  // Server clock is 10 s ahead of this phone.
  const serverAhead = 10000;
  int serverNow() => localNow + serverAhead;

  setUp(() {
    localNow = 1000000;
    transport = FakeTransport();
    engine = FakeEngine();
    container = ProviderContainer(overrides: [
      groupDepsProvider.overrideWithValue(GroupDeps(
        api: FakeApi(),
        transport: () => transport,
        engine: engine,
        now: () => localNow,
      )),
      audioHandlerProvider
          .overrideWith((ref) => Future.error('no audio service in tests')),
    ]);
  });

  tearDown(() => container.dispose());

  /// Moves fake time, the phone's clock and the engine together.
  void elapse(FakeAsync async, int ms) {
    for (var i = 0; i < ms ~/ 10; i++) {
      localNow += 10;
      engine.advance(10);
      async.elapse(const Duration(milliseconds: 10));
    }
  }

  void answerPings() {
    for (final m in transport.sent.where((m) => m['type'] == 'ping').toList()) {
      transport.sent.remove(m);
      // Symmetric network: the server stamps the reply halfway through.
      final t0 = m['t0'] as int;
      transport.serverSays({
        'type': 'pong',
        't0': t0,
        'ts': ((t0 + localNow) / 2).round() + serverAhead
      });
    }
  }

  test('host starts a session and says hello with the host token', () {
    fakeAsync((async) {
      container.read(groupControllerProvider.notifier).startSession(name: 'Me');
      async.flushMicrotasks();
      final hello = transport.sent.firstWhere((m) => m['type'] == 'hello');
      expect(hello['code'], 'K7M2PQ');
      expect(hello['hostToken'], 'host-token');
    });
  });

  test('bad codes are caught before any network call', () {
    fakeAsync((async) {
      container
          .read(groupControllerProvider.notifier)
          .joinSession(codeOrLink: 'abc', name: 'Me');
      async.flushMicrotasks();
      expect(container.read(groupControllerProvider).error, isNotNull);
      expect(transport.sent, isEmpty);
    });
  });

  test(
      'loads on prepare, reports ready, then starts on the shared beat and stays in sync',
      () {
    fakeAsync((async) {
      final c = container.read(groupControllerProvider.notifier);
      c.startSession(name: 'Me');
      async.flushMicrotasks();
      transport.serverSays({
        'type': 'welcome',
        'memberId': 'me',
        'resumeToken': 'r',
        'serverTime': serverNow(),
        'session': session(
            status: 'idle',
            playing: false,
            anchor: serverNow(),
            queue: const []),
      });
      async.flushMicrotasks();

      // Clock sync burst.
      for (var i = 0; i < 10; i++) {
        elapse(async, 120);
        answerPings();
        async.flushMicrotasks();
      }
      expect(container.read(groupControllerProvider).clockOffsetMs,
          closeTo(serverAhead, 1));

      transport.serverSays({'type': 'prepare', 'epoch': 2, 'track': track});
      async.flushMicrotasks();
      expect(
          transport.sent.where((m) => m['type'] == 'ready').single['trackId'],
          't1');

      // Server starts everyone 600 ms from now.
      final start = serverNow() + 600;
      transport.serverSays({
        'type': 'state',
        'serverTime': serverNow(),
        'session':
            session(status: 'playing', playing: true, anchor: start, epoch: 3),
      });
      async.flushMicrotasks();
      expect(engine.playing, isFalse,
          reason: 'waits for the shared start time');

      elapse(async, 590);
      expect(engine.playing, isFalse);
      elapse(async, 20);
      expect(engine.playing, isTrue);

      // Play for 30 s with a fast audio clock; drift correction keeps it close.
      for (var i = 0; i < 300; i++) {
        elapse(async, 100);
        answerPings();
        async.flushMicrotasks();
      }
      final expected = serverNow() - start;
      expect((engine.positionMs - expected).abs(), lessThan(20));
      expect(transport.sent.any((m) => m['type'] == 'report'), isTrue);
    });
  });

  test('a late joiner jumps straight to the current position', () {
    fakeAsync((async) {
      container
          .read(groupControllerProvider.notifier)
          .joinSession(codeOrLink: 'k7m2pq', name: 'Me');
      async.flushMicrotasks();
      // Clock not measured yet: offset 0, so treat local time as server time
      // for this check.
      transport.serverSays({
        'type': 'welcome',
        'memberId': 'me',
        'resumeToken': 'r',
        'serverTime': localNow,
        'session': session(
            status: 'playing',
            playing: true,
            anchor: localNow - 42000,
            position: 1000),
      });
      async.flushMicrotasks();
      // Loads first (prepare path), then starts at about 43 s.
      async.flushMicrotasks();
      expect(engine.loadedTrackId, 't1');
      expect(engine.playing, isTrue);
      expect(engine.positionMs, closeTo(43000, 5));
    });
  });

  test('role changes reach the engine as a mix', () {
    fakeAsync((async) {
      container.read(groupControllerProvider.notifier).startSession(name: 'Me');
      async.flushMicrotasks();
      transport.serverSays({
        'type': 'welcome',
        'memberId': 'me',
        'resumeToken': 'r',
        'serverTime': localNow,
        'session': session(
            status: 'idle', playing: false, anchor: localNow, role: 'left'),
      });
      async.flushMicrotasks();
      expect(engine.mix, RoleMix.of(SpeakerRole.left));
    });
  });

  test('only tracks with a direct https file go into the group queue', () {
    fakeAsync((async) {
      final c = container.read(groupControllerProvider.notifier);
      c.startSession(name: 'Me');
      async.flushMicrotasks();
      UnifiedTrack t(String id, Platform p, String? url) => UnifiedTrack(
            id: id,
            sourceId: id,
            platform: p,
            title: id,
            artists: const [],
            album: UnifiedAlbum(
              id: 'a',
              sourceId: 'a',
              platform: Platform.unknown,
              title: 'A',
              coverUrl: '',
              releaseDate: DateTime(2026),
            ),
            durationMs: 1000,
            streamUrl: url,
            lastPlayed: DateTime(2026),
          );
      final skipped = c.setQueue([
        t('ok', Platform.unknown, 'https://cdn.test/ok.mp3'),
        t('spotify', Platform.spotify, 'https://open.spotify.com/track/x'),
        t('none', Platform.appleMusic, null),
      ]);
      expect(skipped, 2);
      final q = transport.sent.lastWhere((m) => m['type'] == 'queue');
      expect((q['tracks'] as List).length, 1);
    });
  });
}
