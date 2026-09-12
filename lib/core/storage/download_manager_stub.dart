import 'package:isar/isar.dart';
import '../../shared/models/unified.dart';

class DownloadManager {
  DownloadManager(this.isar);

  final Isar isar;

  Future<void> enqueue(UnifiedTrack track, AudioQuality quality) async {}
  Future<void> downloadPlaylist(String playlistId, List<UnifiedTrack> tracks,
      AudioQuality quality) async {}
  Future<void> deleteDownload(String trackId) async {}
  Future<void> deletePlaylistDownloads(List<String> trackIds) async {}
  Future<List<dynamic>> getAllDownloads() async => [];
  Future<List<dynamic>> getDownloadsByPlatform(String platform) async => [];
  Stream<dynamic> get progressStream => const Stream.empty();
  void dispose() {}
}

class DownloadTask {
  final UnifiedTrack track;
  final AudioQuality quality;
  DownloadTask({required this.track, required this.quality});
}

class DownloadProgress {
  final String trackId;
  final double progress;
  final dynamic status;
  final String? error;
  DownloadProgress(this.trackId, this.progress, this.status, {this.error});
}

enum DownloadStatus { started, downloading, completed, failed }
