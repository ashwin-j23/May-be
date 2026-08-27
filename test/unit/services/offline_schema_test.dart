import 'package:flutter_test/flutter_test.dart';
import 'package:soundbridge/core/storage/offline_schema.dart';

void main() {
  group('OfflineSchema', () {
    test('DownloadedTrackSchema is defined', () {
      expect(DownloadedTrackSchema, isNotNull);
    });

    test('OfflinePlaylistSchema is defined', () {
      expect(OfflinePlaylistSchema, isNotNull);
    });

    test('QueuedChangeSchema is defined', () {
      expect(QueuedChangeSchema, isNotNull);
    });

    test('EQPresetSchema is defined', () {
      expect(EQPresetSchema, isNotNull);
    });

    test('AppSettingsSchema is defined', () {
      expect(AppSettingsSchema, isNotNull);
    });
  });
}
