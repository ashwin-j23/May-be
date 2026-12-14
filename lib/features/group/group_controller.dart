import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../shared/models/unified.dart';
import '../../shared/providers/player_providers.dart';
import '../../shared/utils/logger.dart';
import 'data/group_api.dart';
import 'engine/group_audio_engine.dart';
import 'engine/soloud_group_engine.dart';
import 'models/group_models.dart';
import 'sync/clock_sync.dart';
import 'sync/drift_controller.dart';
import 'sync/role_mix.dart';

enum GroupPhase { idle, connecting, joined, reconnecting, ended }

@immutable
class GroupState {
  final GroupPhase phase;
  final GroupSession? session;
  final String? memberId;
  final String? joinUrl;
  final String? error;
  final String? loadError;
  final bool loading;

  /// This phone's output latency setting (Bluetooth, slow speakers).
  final int latencyMs;

  /// Last measured clock figures, for the sync panel.
  final double clockOffsetMs;
  final int rttMs;
  final double? syncErrorMs;

  const GroupState({
    this.phase = GroupPhase.idle,
    this.session,
    this.memberId,
    this.joinUrl,
    this.error,
    this.loadError,
    this.loading = false,
    this.latencyMs = 0,
    this.clockOffsetMs = 0,
    this.rttMs = 0,
    this.syncErrorMs,
  });

  bool get inSession =>
      session != null && phase != GroupPhase.idle && phase != GroupPhase.ended;
  GroupMember? get me => session?.member(memberId);
  bool get isHost => memberId != null && session?.hostId == memberId;
  SyncQuality get syncQuality => SyncQuality.of(syncErrorMs?.round());

  GroupState copyWith({
    GroupPhase? phase,
    GroupSession? session,
    String? memberId,
    String? joinUrl,
    String? error,
    bool clearError = false,
    String? loadError,
    bool clearLoadError = false,
    bool? loading,
    int? latencyMs,
    double? clockOffsetMs,
    int? rttMs,
    double? syncErrorMs,
  }) {
    return GroupState(
      phase: phase ?? this.phase,
      session: session ?? this.session,
      memberId: memberId ?? this.memberId,
      joinUrl: joinUrl ?? this.joinUrl,
      error: clearError ? null : (error ?? this.error),
      loadError: clearLoadError ? null : (loadError ?? this.loadError),
      loading: loading ?? this.loading,
      latencyMs: latencyMs ?? this.latencyMs,
      clockOffsetMs: clockOffsetMs ?? this.clockOffsetMs,
      rttMs: rttMs ?? this.rttMs,
      syncErrorMs: syncErrorMs ?? this.syncErrorMs,
    );
  }
}

/// Dependencies the controller needs; overridden in tests.
class GroupDeps {
  final GroupApi api;
  final GroupTransport Function() transport;
  final GroupAudioEngine engine;

  /// Monotonic local time in ms. Wall-clock changes on the phone must not
  /// move the schedule, so the default is a stopwatch.
  final int Function() now;

  /// Keeps the screen on during a session so the phone keeps playing.
  final void Function(bool on) keepAwake;

  /// This phone's saved speaker delay, kept between sessions.
  final Future<int?> Function() loadLatency;
  final Future<void> Function(int ms) saveLatency;

  GroupDeps({
    required this.api,
    required this.transport,
    required this.engine,
    required this.now,
    void Function(bool on)? keepAwake,
    Future<int?> Function()? loadLatency,
    Future<void> Function(int ms)? saveLatency,
  })  : keepAwake = keepAwake ?? ((_) {}),
        loadLatency = loadLatency ?? (() async => null),
        saveLatency = saveLatency ?? ((_) async {});

  factory GroupDeps.live() {
    final watch = Stopwatch()..start();
    final base = DateTime.now().millisecondsSinceEpoch;
    return GroupDeps(
      api: GroupApi(),
      transport: WebSocketGroupTransport.new,
      engine: SoLoudGroupEngine(),
      now: () => base + watch.elapsedMilliseconds,
      keepAwake: (on) {
        (on ? WakelockPlus.enable() : WakelockPlus.disable())
            .catchError((_) {});
      },
      loadLatency: () async {
        try {
          return int.tryParse(await _storage.read(key: _latencyKey) ?? '');
        } catch (_) {
          return null;
        }
      },
      saveLatency: (ms) async {
        try {
          await _storage.write(key: _latencyKey, value: '$ms');
        } catch (_) {}
      },
    );
  }
}

const _storage = FlutterSecureStorage();
const _latencyKey = 'group_speaker_latency_ms';

final groupDepsProvider = Provider<GroupDeps>((ref) => GroupDeps.live());

final groupControllerProvider =
    NotifierProvider<GroupController, GroupState>(GroupController.new);

/// Runs one phone's part of a Group Speaker session: the connection, the
/// clock sync, loading tracks, scheduling starts and the drift loop.
class GroupController extends Notifier<GroupState> {
  static const _tick = Duration(milliseconds: 200);
  static const _maxReconnectWindow = Duration(minutes: 2);

  late GroupDeps _deps;
  final ClockSync _clock = ClockSync();
  final DriftController _drift = DriftController();

  GroupTransport? _transport;
  StreamSubscription<Map<String, dynamic>>? _sub;
  String? _code;
  String? _name;
  String? _hostToken;
  String? _resumeToken;
  bool _leaving = false;

  /// Bumped on every leave or new session, so a connect that finishes late
  /// for an old session closes itself instead of rejoining.
  int _generation = 0;
  int _reconnectAttempt = 0;
  int? _disconnectedAt;

  Timer? _pingTimer;
  Timer? _tickTimer;
  Timer? _startTimer;
  Timer? _reconnectTimer;
  int _appliedEpoch = -1;
  int _ticks = 0;
  String? _loadingTrackId;

  @override
  GroupState build() {
    _deps = ref.watch(groupDepsProvider);
    ref.onDispose(_teardown);
    return const GroupState();
  }

  // ---------------------------------------------------------------------------
  // Joining and leaving

  /// Starts a new session with this phone as host.
  Future<void> startSession({required String name}) async {
    state = const GroupState(phase: GroupPhase.connecting);
    try {
      final created = await _deps.api.create();
      _hostToken = created.hostToken;
      state = state.copyWith(joinUrl: created.joinUrl);
      await _open(created.code, name);
    } catch (e) {
      _fail(e);
    }
  }

  /// Joins someone else's session by code or link.
  Future<void> joinSession(
      {required String codeOrLink, required String name}) async {
    final code = parseGroupCode(codeOrLink);
    if (code == null) {
      state = const GroupState(
          error:
              'That code does not look right. It has 6 letters and numbers.');
      return;
    }
    state = const GroupState(phase: GroupPhase.connecting);
    try {
      final info = await _deps.api.lookup(code);
      if (info.full) {
        state = const GroupState(error: 'This session is full (16 phones).');
        return;
      }
      _hostToken = null;
      state = state.copyWith(joinUrl: '${_webBase()}/g/$code');
      await _open(code, name);
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> leave() async {
    _leaving = true;
    _generation++;
    _transport?.send({'type': 'leave'});
    await _teardown();
    state = const GroupState();
    _leaving = false;
  }

  String _webBase() {
    final j = state.joinUrl;
    if (j != null) return j.substring(0, j.lastIndexOf('/g/'));
    return 'https://maybe.app';
  }

  Future<void> _open(String code, String name) async {
    _code = code;
    _name = name;
    _resumeToken = null;
    _clock.reset();
    _appliedEpoch = -1;
    // Group mode owns the speaker: pause normal playback.
    try {
      final handler = await ref.read(audioHandlerProvider.future);
      await handler.pause();
    } catch (_) {/* Not fatal. */}
    _generation++;
    _deps.keepAwake(true);
    final saved = await _deps.loadLatency();
    if (saved != null) state = state.copyWith(latencyMs: saved);
    await _deps.engine.init();
    await _connect();
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(_tick, (_) => _onTick());
  }

  Future<void> _connect() async {
    final generation = _generation;
    final transport = _deps.transport();
    final stream = await transport.connect(_deps.api.socketUri);
    if (generation != _generation || _leaving) {
      await transport.close();
      return;
    }
    _transport = transport;
    _sub = stream.listen(_onMessage,
        onDone: _onClosed, onError: (_) => _onClosed());
    transport.send({
      'type': 'hello',
      'code': _code,
      'name': _name,
      'device': defaultTargetPlatform.name,
      if (_hostToken != null) 'hostToken': _hostToken,
      if (_resumeToken != null && state.memberId != null)
        'resume': {'memberId': state.memberId, 'resumeToken': _resumeToken},
    });
  }

  void _onClosed() {
    _pingTimer?.cancel();
    _sub = null;
    _transport = null;
    if (_leaving ||
        state.phase == GroupPhase.idle ||
        state.phase == GroupPhase.ended) return;
    _disconnectedAt ??= _deps.now();
    state = state.copyWith(phase: GroupPhase.reconnecting);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    final gone = _deps.now() - (_disconnectedAt ?? _deps.now());
    if (gone > _maxReconnectWindow.inMilliseconds) {
      _end('Lost the connection to the session.');
      return;
    }
    // 0.5 s, 1 s, 2 s, 4 s, then every 8 s. Audio keeps playing meanwhile.
    final delay = math.min(8000, 500 * (1 << math.min(_reconnectAttempt, 4)));
    _reconnectAttempt++;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(milliseconds: delay), () async {
      try {
        await _connect();
      } catch (_) {
        _onClosed();
      }
    });
  }

  void _fail(Object e) {
    AudioLogger.e('Group session error', error: e);
    final msg = e is GroupApiException
        ? e.message
        : 'Could not reach the session. Check your connection.';
    _teardown();
    state = GroupState(error: msg);
  }

  void _end(String reason) {
    _teardown();
    state = state.copyWith(phase: GroupPhase.ended, error: reason);
  }

  Future<void> _teardown() async {
    _deps.keepAwake(false);
    for (final t in [_pingTimer, _tickTimer, _startTimer, _reconnectTimer]) {
      t?.cancel();
    }
    await _sub?.cancel();
    _sub = null;
    await _transport?.close();
    _transport = null;
    _disconnectedAt = null;
    _reconnectAttempt = 0;
    try {
      await _deps.engine.unload();
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Messages from the hub

  @visibleForTesting
  void onMessageForTest(Map<String, dynamic> m) => _onMessage(m);

  void _onMessage(Map<String, dynamic> m) {
    switch (m['type']) {
      case 'welcome':
        _resumeToken = m['resumeToken'] as String;
        _reconnectAttempt = 0;
        _disconnectedAt = null;
        final session = GroupSession.fromJson(
            Map<String, dynamic>.from(m['session'] as Map));
        state = state.copyWith(
          phase: GroupPhase.joined,
          memberId: m['memberId'] as String,
          session: session,
          clearError: true,
        );
        _startPinging();
        if (state.latencyMs != 0)
          _send({'type': 'self', 'latencyMs': state.latencyMs});
        _applySession(session);
      case 'pong':
        _clock.addSample(
          t0: (m['t0'] as num).toInt(),
          serverMs: (m['ts'] as num).toInt(),
          t3: _deps.now(),
        );
        state = state.copyWith(
            clockOffsetMs: _clock.offsetMs, rttMs: _clock.bestRttMs);
        // The first good samples may move the schedule.
        if (_clock.sampleCount <= 4 && state.session != null) {
          _appliedEpoch = -1;
          _applySession(state.session!);
        }
      case 'state':
        final session = GroupSession.fromJson(
            Map<String, dynamic>.from(m['session'] as Map));
        state = state.copyWith(session: session);
        _applySession(session);
      case 'prepare':
        _prepare(
            GroupTrack.fromJson(Map<String, dynamic>.from(m['track'] as Map)));
      case 'error':
        state = state.copyWith(error: m['message'] as String?);
        if (m['code'] == 'session_not_found') _end('This session has ended.');
        if (m['code'] == 'kicked')
          _end('The host removed you from the session.');
      case 'kicked':
        _end('The host removed you from the session.');
      case 'ended':
        _end('The session has ended.');
    }
  }

  void _send(Map<String, dynamic> m) => _transport?.send(m);

  void _startPinging() {
    _pingTimer?.cancel();
    var burst = 0;
    // A quick burst for a first estimate, then one ping every 2 s.
    _pingTimer = Timer.periodic(const Duration(milliseconds: 120), (t) {
      _send({'type': 'ping', 't0': _deps.now()});
      if (++burst >= 8) {
        t.cancel();
        _pingTimer = Timer.periodic(const Duration(seconds: 2), (_) {
          _send({'type': 'ping', 't0': _deps.now()});
        });
      }
    });
  }

  Future<void> _prepare(GroupTrack track) async {
    if (_deps.engine.loadedTrackId == track.id) {
      _send({'type': 'ready', 'trackId': track.id});
      return;
    }
    if (_loadingTrackId == track.id) return;
    _loadingTrackId = track.id;
    state = state.copyWith(loading: true, clearLoadError: true);
    try {
      await _deps.engine.load(track);
      // Superseded by a newer track, or the engine skipped this load.
      if (_loadingTrackId != track.id || _deps.engine.loadedTrackId != track.id)
        return;
      _send({'type': 'ready', 'trackId': track.id});
      state = state.copyWith(loading: false);
      _appliedEpoch = -1;
      if (state.session != null) _applySession(state.session!);
    } catch (e) {
      AudioLogger.e('Group track load failed', error: e);
      state = state.copyWith(
          loading: false,
          loadError: 'Could not load "${track.title}" on this phone.');
    } finally {
      if (_loadingTrackId == track.id) _loadingTrackId = null;
    }
  }

  // ---------------------------------------------------------------------------
  // Scheduling

  /// Server time this phone's audio should match now: ahead by its output
  /// latency, behind by its zone's delay.
  int _effectiveServerNow(GroupSession s) {
    final me = s.member(state.memberId);
    final zoneDelay = me == null ? 0 : s.zone(me.zone).delayMs;
    return _clock.toServer(_deps.now()) + state.latencyMs - zoneDelay;
  }

  void _applySession(GroupSession s) {
    final me = s.member(state.memberId);
    if (me != null) {
      final zone = s.zone(me.zone);
      _deps.engine.applyMix(RoleMix.of(me.role,
          memberVolume: me.volume, zoneVolume: zone.volume));
    }

    final track = s.currentTrack;
    final p = s.playback;
    if (track == null || p.status == GroupPlaybackStatus.idle) {
      _startTimer?.cancel();
      _deps.engine.pause();
      return;
    }
    if (_deps.engine.loadedTrackId != track.id) {
      _deps.engine.pause();
      _prepare(track);
      return;
    }
    if (p.epoch == _appliedEpoch) return;
    _appliedEpoch = p.epoch;
    _drift.reset();
    _startTimer?.cancel();

    final now = _effectiveServerNow(s);
    if (p.playing) {
      final wait = p.anchorServerMs - now;
      if (wait > 0) {
        // Start is in the future: line up, then go exactly on time.
        _deps.engine.pause();
        _deps.engine.seek(p.positionMs);
        _startTimer = Timer(Duration(milliseconds: wait), () {
          _deps.engine.start(p.positionAt(_effectiveServerNow(s)));
        });
      } else {
        _deps.engine.start(p.positionAt(now));
      }
    } else {
      final wait = p.anchorServerMs - now;
      void stop() {
        _deps.engine.pause();
        _deps.engine.seek(p.positionMs);
      }

      if (wait > 0 && _deps.engine.isPlaying) {
        _startTimer = Timer(Duration(milliseconds: wait), stop);
      } else {
        stop();
      }
    }
  }

  void _onTick() {
    final s = state.session;
    if (s == null || !_deps.engine.isPlaying || !s.playback.playing) return;
    final now = _effectiveServerNow(s);
    if (now < s.playback.anchorServerMs) return; // Not started yet.
    final expected = s.playback.positionAt(now);
    final track = s.currentTrack;
    if (track != null && expected >= track.durationMs) return;

    final d =
        _drift.decide(actualMs: _deps.engine.positionMs, expectedMs: expected);
    switch (d.action) {
      case DriftAction.seek:
        _deps.engine.seek(d.seekToMs!);
        _deps.engine.setRate(1);
      case DriftAction.adjustRate:
        _deps.engine.setRate(d.rate);
      case DriftAction.none:
        break;
    }
    if (++_ticks % 5 == 0) {
      state = state.copyWith(syncErrorMs: d.errorMs);
      _send(
          {'type': 'report', 'errorMs': d.errorMs, 'rttMs': _clock.bestRttMs});
    }
  }

  /// Where the shared track is now, for progress bars. Null before the
  /// clock is measured or when nothing is loaded.
  int? currentPositionMs() {
    final s = state.session;
    if (s == null || s.currentTrack == null) return null;
    final pos = s.playback.positionAt(_clock.toServer(_deps.now()));
    return pos.clamp(0, s.currentTrack!.durationMs);
  }

  // ---------------------------------------------------------------------------
  // This phone's settings

  /// Changes the speaker delay on this phone. With [commit] false (while a
  /// slider is being dragged) only the screen updates; the audio and the
  /// server follow on commit.
  void setLatency(int ms, {bool commit = true}) {
    final v = ms.clamp(-500, 1000);
    state = state.copyWith(latencyMs: v);
    if (!commit) return;
    _appliedEpoch = -1;
    if (state.session != null) _applySession(state.session!);
    _send({'type': 'self', 'latencyMs': v});
    unawaited(_deps.saveLatency(v));
  }

  // ---------------------------------------------------------------------------
  // Host controls

  void play() => _send({'type': 'cmd', 'action': 'play'});
  void pause() => _send({'type': 'cmd', 'action': 'pause'});
  void next() => _send({'type': 'cmd', 'action': 'next'});
  void previous() => _send({'type': 'cmd', 'action': 'prev'});
  void seek(int positionMs) =>
      _send({'type': 'cmd', 'action': 'seek', 'positionMs': positionMs});
  void jumpTo(int index) =>
      _send({'type': 'cmd', 'action': 'jump', 'index': index});

  /// Replaces the group queue. Returns how many tracks were skipped because
  /// they cannot be synced.
  int setQueue(List<UnifiedTrack> tracks, {int startIndex = 0}) {
    final start = startIndex < tracks.length ? tracks[startIndex] : null;
    final usable = <GroupTrack>[];
    var startAt = 0;
    for (final t in tracks) {
      final g = GroupTrack.fromUnified(t);
      if (g == null) continue;
      if (identical(t, start)) startAt = usable.length;
      usable.add(g);
    }
    if (usable.isNotEmpty) {
      _send({
        'type': 'queue',
        'op': 'set',
        'tracks': [for (final g in usable.take(200)) g.toJson()],
        'index': startAt,
      });
    }
    return tracks.length - usable.length;
  }

  /// Adds tracks to the end of the queue. Returns how many were skipped.
  int addToQueue(List<UnifiedTrack> tracks) {
    final usable =
        tracks.map(GroupTrack.fromUnified).whereType<GroupTrack>().toList();
    if (usable.isNotEmpty) {
      _send({
        'type': 'queue',
        'op': 'add',
        'tracks': [for (final g in usable) g.toJson()]
      });
    }
    return tracks.length - usable.length;
  }

  void removeFromQueue(int index) =>
      _send({'type': 'queue', 'op': 'remove', 'index': index});
  void moveInQueue(int from, int to) =>
      _send({'type': 'queue', 'op': 'move', 'index': from, 'to': to});

  void setRole(String memberId, SpeakerRole role) =>
      _send({'type': 'member', 'memberId': memberId, 'role': role.name});
  void setMemberVolume(String memberId, double volume) =>
      _send({'type': 'member', 'memberId': memberId, 'volume': volume});
  void setMemberZone(String memberId, String zone) =>
      _send({'type': 'member', 'memberId': memberId, 'zone': zone});
  void autoArrange() => _send({'type': 'autoArrange'});
  void upsertZone(String name, {double volume = 1, int delayMs = 0}) => _send(
      {'type': 'zone', 'name': name, 'volume': volume, 'delayMs': delayMs});
  void kick(String memberId) => _send({'type': 'kick', 'memberId': memberId});
  void makeHost(String memberId) =>
      _send({'type': 'transferHost', 'memberId': memberId});
}
