import 'package:flutter_test/flutter_test.dart';
import 'package:maybe/features/group/models/group_models.dart';
import 'package:maybe/features/group/sync/clock_sync.dart';
import 'package:maybe/features/group/sync/drift_controller.dart';
import 'package:maybe/features/group/sync/role_mix.dart';

void main() {
  group('ClockSync', () {
    test('finds the offset from symmetric round trips', () {
      final c = ClockSync();
      // Server is 5000 ms ahead; one-way delay 10 ms.
      for (var i = 0; i < 5; i++) {
        final t0 = 1000 + i * 100;
        c.addSample(t0: t0, serverMs: t0 + 10 + 5000, t3: t0 + 20);
      }
      expect(c.isReady, isTrue);
      expect(c.offsetMs, closeTo(5000, 0.5));
      expect(c.bestRttMs, 20);
      expect(c.toLocal(c.toServer(123456)), 123456);
    });

    test('ignores slow, lopsided samples', () {
      final c = ClockSync();
      for (var i = 0; i < 8; i++) {
        final t0 = i * 1000;
        c.addSample(t0: t0, serverMs: t0 + 5 + 300, t3: t0 + 10); // good
      }
      // Wi-Fi spikes: long and asymmetric, would skew the offset by ~200 ms.
      for (var i = 0; i < 6; i++) {
        final t0 = 10000 + i * 1000;
        c.addSample(t0: t0, serverMs: t0 + 420 + 300, t3: t0 + 440);
      }
      expect(c.offsetMs, closeTo(300, 1));
    });

    test('drops impossible samples', () {
      final c = ClockSync();
      c.addSample(t0: 100, serverMs: 1, t3: 50);
      expect(c.sampleCount, 0);
    });
  });

  group('DriftController', () {
    test('does nothing inside the deadband', () {
      final d = DriftController();
      final r = d.decide(actualMs: 10005, expectedMs: 10000);
      expect(r.action, DriftAction.adjustRate);
      expect(r.rate, 1);
    });

    test('slows down when ahead and speeds up when behind', () {
      final ahead =
          DriftController().decide(actualMs: 10040, expectedMs: 10000);
      expect(ahead.rate, lessThan(1));
      final behind =
          DriftController().decide(actualMs: 9960, expectedMs: 10000);
      expect(behind.rate, greaterThan(1));
    });

    test('caps the speed change so pitch shift stays inaudible', () {
      final r = DriftController().decide(actualMs: 10140, expectedMs: 10000);
      expect(r.rate, closeTo(0.985, 1e-9));
    });

    test('seeks when far off', () {
      final r = DriftController().decide(actualMs: 12000, expectedMs: 10000);
      expect(r.action, DriftAction.seek);
      expect(r.seekToMs, 10000);
    });

    test('keeps correcting until settled, then stops', () {
      final d = DriftController(smoothing: 1);
      expect(d.decide(actualMs: 1020, expectedMs: 1000).rate, lessThan(1));
      // 6 ms is inside the deadband but not settled yet.
      expect(d.decide(actualMs: 1006, expectedMs: 1000).rate, lessThan(1));
      expect(d.decide(actualMs: 1002, expectedMs: 1000).rate, 1);
    });

    test('converges in a simulation with a fast clock', () {
      // This phone's audio runs 0.3 % fast and starts 60 ms late.
      final d = DriftController();
      var actual = -60.0;
      var rate = 1.0;
      for (var t = 0; t < 30000; t += 200) {
        final r = d.decide(actualMs: actual.round(), expectedMs: t);
        if (r.action == DriftAction.seek) actual = r.seekToMs!.toDouble();
        rate = r.rate;
        actual += 200 * rate * 1.003;
      }
      expect((actual - 30000).abs(), lessThan(15));
    });
  });

  group('RoleMix', () {
    test('left and right keep one channel', () {
      final l = RoleMix.of(SpeakerRole.left);
      expect([l.panLeft, l.panRight], [1, 0]);
      final r = RoleMix.of(SpeakerRole.right);
      expect([r.panLeft, r.panRight], [0, 1]);
    });

    test('bass gets a low-pass and muted is silent', () {
      expect(RoleMix.of(SpeakerRole.bass).lowPassHz, 150);
      expect(RoleMix.of(SpeakerRole.muted).volume, 0);
    });

    test('member and zone volume multiply', () {
      expect(
          RoleMix.of(SpeakerRole.stereo, memberVolume: 0.5, zoneVolume: 0.5)
              .volume,
          0.25);
    });
  });

  group('parseGroupCode', () {
    test('accepts codes, links and app links', () {
      expect(parseGroupCode('k7m2pq'), 'K7M2PQ');
      expect(parseGroupCode(' K7M-2PQ '), 'K7M2PQ');
      expect(parseGroupCode('https://maybe.app/g/K7M2PQ'), 'K7M2PQ');
      expect(parseGroupCode('maybe://maybe.app/g/K7M2PQ'), 'K7M2PQ');
    });

    test('rejects ambiguous characters and wrong lengths', () {
      expect(parseGroupCode('K7M2P0'), isNull); // zero
      expect(parseGroupCode('K7M2PI'), isNull); // I
      expect(parseGroupCode('K7M2P'), isNull);
    });
  });

  group('PlaybackAnchor', () {
    test('advances only while playing', () {
      const playing = PlaybackAnchor(
        status: GroupPlaybackStatus.playing,
        trackIndex: 0,
        positionMs: 1000,
        anchorServerMs: 50000,
        playing: true,
        epoch: 3,
      );
      expect(playing.positionAt(50500), 1500);
      expect(
          playing.positionAt(49800), 800); // Before the start: not yet there.
      const paused = PlaybackAnchor(
        status: GroupPlaybackStatus.paused,
        trackIndex: 0,
        positionMs: 1000,
        anchorServerMs: 50000,
        playing: false,
        epoch: 4,
      );
      expect(paused.positionAt(90000), 1000);
    });
  });
}
