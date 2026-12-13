import 'package:isar/isar.dart';
import '../../shared/models/unified.dart';

part 'offline_schema.g.dart';

@collection
class DownloadedTrack {
  Id id = Isar.autoIncrement;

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

  @enumerated
  late AudioQuality quality;

  late DateTime downloadedAt;

  late DateTime lastPlayedAt;

  int playCount = 0;
}

@collection
class OfflinePlaylist {
  Id id = Isar.autoIncrement;

  @Index()
  late String playlistId;

  late String name;

  late String coverUrl;

  late List<Id> trackIds;
}

@collection
class QueuedChange {
  Id id = Isar.autoIncrement;

  @Index()
  late String changeId;

  @enumerated
  late ChangeType type;

  late String entityType;

  late String entityId;

  late String payloadJson;

  late DateTime createdAt;

  late int retryCount;

  @enumerated
  ChangeStatus status = ChangeStatus.pending;
}

enum ChangeType { create, update, delete, add, remove }

enum ChangeStatus { pending, syncing, completed, failed }

@collection
class EQPreset {
  Id id = Isar.autoIncrement;

  @Index()
  late String genre;

  late List<double> gains;

  late DateTime updatedAt;
}

@collection
class AppSettings {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String key;

  late String value;
}
