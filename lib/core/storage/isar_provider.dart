import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'offline_schema.dart';

final isarProvider = Provider<Future<Isar?>>((ref) async {
  if (kIsWeb) {
    return null;
  }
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
