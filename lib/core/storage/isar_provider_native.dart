// Native (mobile/desktop) Isar provider. Selected by isar_provider.dart
// on platforms with dart:io. Never compiled for web: the generated Isar
// schema uses 64-bit ids that JavaScript cannot represent.
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'offline_schema.dart';

final isarProvider = Provider<Future<Isar?>>((ref) async {
  final dir = await getApplicationDocumentsDirectory();
  return await Isar.open(
    [
      DownloadedTrackSchema,
      OfflinePlaylistSchema,
      QueuedChangeSchema,
      EQPresetSchema,
      AppSettingsSchema,
    ],
    directory: dir.path,
  );
});
