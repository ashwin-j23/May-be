import 'package:isar/isar.dart';
import '../../shared/models/unified.dart';

part 'offline_schema.g.dart';

@collection
class DownloadedTrack {
  Id id;

  @Index()
  late String trackId;

  late String platform;

  late String title;

  late String artist;

  late String album;

  late String coverUrl;

  late String filePath;

  late int fileSizeBytes;

  late int durationMs;

  late AudioQuality quality;

  late DateTime downloadedAt;

  late DateTime lastPlayedAt;

  int playCount = 0;
}

@collection
class OfflinePlaylist {
  Id id;

  @Index()
  late String playlistId;

  late String name;

  late String coverUrl;

  late List<Id> trackIds;
}

@collection
class QueuedChange {
  Id id;

  @Index()
  late String changeId;

  late ChangeType type;

  late String entityType;

  late String entityId;

  late String payloadJson;

  late DateTime createdAt;

  late int retryCount;

  ChangeStatus status = ChangeStatus.pending;
}

enum ChangeType { create, update, delete, add, remove }
enum ChangeStatus { pending, syncing, completed, failed }

@collection
class EQPreset {
  Id id;

  @Index()
  late String genre;

  late List<double> gains;

  late DateTime updatedAt;
}

@collection
class AppSettings {
  @Index(unique: true)
  late String key;

  late String value;
}