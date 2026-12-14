import '../../../shared/models/unified.dart';

/// Join codes use this alphabet (no 0/O or 1/I/L). Must match the backend.
const groupCodeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const groupCodeLength = 6;

/// Normalises what a person typed or scanned into a join code, or null.
///
/// Accepts a bare code ("k7m-2pq"), a web link (https://maybe.app/g/K7M2PQ)
/// or an app link (maybe://maybe.app/g/K7M2PQ).
String? parseGroupCode(String input) {
  var text = input.trim();
  final uri = Uri.tryParse(text);
  if (uri != null && uri.hasScheme && uri.pathSegments.isNotEmpty) {
    text = uri.pathSegments.last;
  }
  final cleaned = text.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '');
  if (cleaned.length != groupCodeLength) return null;
  for (final ch in cleaned.split('')) {
    if (!groupCodeAlphabet.contains(ch)) return null;
  }
  return cleaned;
}

/// What a phone plays in the group.
enum SpeakerRole {
  stereo('Stereo', 'Full mix'),
  left('Left', 'Left channel only'),
  right('Right', 'Right channel only'),
  center('Centre', 'Full mix, placed in the middle'),
  bass('Bass', 'Low end only'),
  muted('Muted', 'Stays in sync, silent');

  final String label;
  final String description;
  const SpeakerRole(this.label, this.description);

  static SpeakerRole parse(String? s) => SpeakerRole.values
      .firstWhere((r) => r.name == s, orElse: () => SpeakerRole.stereo);
}

enum GroupPlaybackStatus { idle, preparing, playing, paused }

/// A track as the group sees it: one URL every phone can fetch.
class GroupTrack {
  final String id;
  final String title;
  final String artist;
  final String? artUrl;
  final int durationMs;
  final String streamUrl;
  final String? platform;

  const GroupTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.durationMs,
    required this.streamUrl,
    this.artUrl,
    this.platform,
  });

  /// Only tracks with a direct https audio file can play in sync. DRM
  /// services (Spotify, Apple Music) and YouTube give no such file.
  static bool isSyncable(UnifiedTrack t) {
    final url = t.streamUrl;
    if (url == null || !url.startsWith('https://')) return false;
    final host = Uri.tryParse(url)?.host ?? '';
    return !host.endsWith('spotify.com') &&
        !host.endsWith('apple.com') &&
        t.durationMs > 0;
  }

  /// Converts a library track, or returns null when it cannot be synced.
  static GroupTrack? fromUnified(UnifiedTrack t) {
    if (!isSyncable(t)) return null;
    return GroupTrack(
      id: t.id,
      title: t.title,
      artist: t.artistNames,
      artUrl: t.album.coverUrl.isEmpty ? null : t.album.coverUrl,
      durationMs: t.durationMs,
      streamUrl: t.streamUrl!,
      platform: t.platform.name,
    );
  }

  factory GroupTrack.fromJson(Map<String, dynamic> j) => GroupTrack(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        artist: j['artist'] as String? ?? '',
        artUrl: j['artUrl'] as String?,
        durationMs: (j['durationMs'] as num).toInt(),
        streamUrl: j['streamUrl'] as String,
        platform: j['platform'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        if (artUrl != null) 'artUrl': artUrl,
        'durationMs': durationMs,
        'streamUrl': streamUrl,
        if (platform != null) 'platform': platform,
      };
}

/// The shared timeline: at server time [anchorServerMs] the track is at
/// [positionMs]; while [playing] it advances one ms per ms.
class PlaybackAnchor {
  final GroupPlaybackStatus status;
  final int trackIndex;
  final int positionMs;
  final int anchorServerMs;
  final bool playing;
  final int epoch;

  const PlaybackAnchor({
    required this.status,
    required this.trackIndex,
    required this.positionMs,
    required this.anchorServerMs,
    required this.playing,
    required this.epoch,
  });

  static const idle = PlaybackAnchor(
    status: GroupPlaybackStatus.idle,
    trackIndex: 0,
    positionMs: 0,
    anchorServerMs: 0,
    playing: false,
    epoch: 0,
  );

  /// Where the track should be at [serverMs]. Before a scheduled start it is
  /// negative, meaning "not yet".
  int positionAt(int serverMs) =>
      playing ? positionMs + (serverMs - anchorServerMs) : positionMs;

  factory PlaybackAnchor.fromJson(Map<String, dynamic> j) => PlaybackAnchor(
        status: GroupPlaybackStatus.values.firstWhere(
          (s) => s.name == j['status'],
          orElse: () => GroupPlaybackStatus.idle,
        ),
        trackIndex: (j['trackIndex'] as num).toInt(),
        positionMs: (j['positionMs'] as num).toInt(),
        anchorServerMs: (j['anchorServerMs'] as num).toInt(),
        playing: j['playing'] as bool,
        epoch: (j['epoch'] as num).toInt(),
      );
}

class GroupMember {
  final String id;
  final String name;
  final String device;
  final SpeakerRole role;
  final double volume;
  final String zone;
  final int latencyMs;
  final bool isHost;
  final bool connected;
  final String? loadedTrackId;
  final int? syncErrorMs;
  final int? rttMs;

  const GroupMember({
    required this.id,
    required this.name,
    required this.device,
    required this.role,
    required this.volume,
    required this.zone,
    required this.latencyMs,
    required this.isHost,
    required this.connected,
    this.loadedTrackId,
    this.syncErrorMs,
    this.rttMs,
  });

  SyncQuality get syncQuality => SyncQuality.of(connected ? syncErrorMs : null);

  factory GroupMember.fromJson(Map<String, dynamic> j) => GroupMember(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Phone',
        device: j['device'] as String? ?? 'phone',
        role: SpeakerRole.parse(j['role'] as String?),
        volume: (j['volume'] as num? ?? 1).toDouble(),
        zone: j['zone'] as String? ?? 'Main',
        latencyMs: (j['latencyMs'] as num? ?? 0).toInt(),
        isHost: j['isHost'] as bool? ?? false,
        connected: j['connected'] as bool? ?? true,
        loadedTrackId: j['loadedTrackId'] as String?,
        syncErrorMs: (j['syncErrorMs'] as num?)?.toInt(),
        rttMs: (j['rttMs'] as num?)?.toInt(),
      );
}

class GroupZone {
  final String name;
  final double volume;
  final int delayMs;
  const GroupZone(
      {required this.name, required this.volume, required this.delayMs});

  factory GroupZone.fromJson(Map<String, dynamic> j) => GroupZone(
        name: j['name'] as String,
        volume: (j['volume'] as num).toDouble(),
        delayMs: (j['delayMs'] as num).toInt(),
      );
}

enum SyncQuality {
  tight('In sync'),
  ok('Close'),
  drifting('Drifting'),
  unknown('Measuring');

  final String label;
  const SyncQuality(this.label);

  static SyncQuality of(int? errorMs) {
    if (errorMs == null) return SyncQuality.unknown;
    final e = errorMs.abs();
    if (e <= 20) return SyncQuality.tight;
    if (e <= 60) return SyncQuality.ok;
    return SyncQuality.drifting;
  }
}

class GroupSession {
  final String code;
  final String? hostId;
  final List<GroupTrack> queue;
  final PlaybackAnchor playback;
  final List<GroupMember> members;
  final List<GroupZone> zones;

  const GroupSession({
    required this.code,
    required this.hostId,
    required this.queue,
    required this.playback,
    required this.members,
    required this.zones,
  });

  GroupTrack? get currentTrack =>
      playback.trackIndex < queue.length ? queue[playback.trackIndex] : null;

  GroupMember? member(String? id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  GroupZone zone(String name) => zones.firstWhere(
        (z) => z.name == name,
        orElse: () => const GroupZone(name: 'Main', volume: 1, delayMs: 0),
      );

  factory GroupSession.fromJson(Map<String, dynamic> j) => GroupSession(
        code: j['code'] as String,
        hostId: j['hostId'] as String?,
        queue: [
          for (final t in (j['queue'] as List? ?? const []))
            GroupTrack.fromJson(Map<String, dynamic>.from(t as Map)),
        ],
        playback: PlaybackAnchor.fromJson(
            Map<String, dynamic>.from(j['playback'] as Map)),
        members: [
          for (final m in (j['members'] as List? ?? const []))
            GroupMember.fromJson(Map<String, dynamic>.from(m as Map)),
        ],
        zones: [
          for (final z in (j['zones'] as List? ?? const []))
            GroupZone.fromJson(Map<String, dynamic>.from(z as Map)),
        ],
      );
}
