import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:isar/isar.dart';
import 'package:rxdart/rxdart.dart';
import 'package:flutter/foundation.dart';
import '../../shared/models/unified.dart';
import 'offline_schema.dart';

class DownloadManager {
  static const _maxConcurrent = 3;
  static const _maxStorageBytes = 10 * 1024 * 1024 * 1024; // 10 GB

  final List<DownloadTask> _queue = [];
  bool _isProcessing = false;
  int _activeDownloads = 0;

  final Isar isar;
  final BehaviorSubject<DownloadProgress> _progressSubject = BehaviorSubject<DownloadProgress>.seeded(
    DownloadProgress('', 0.0, DownloadStatus.started)
  );

  Stream<DownloadProgress> get progressStream => _progressSubject.stream;

  DownloadManager(this.isar);

  Future<void> enqueue(UnifiedTrack track, AudioQuality quality) async {
    if (kIsWeb) return;

    if (await isar.downloadedTracks.filter().trackIdEqualTo(track.id).findFirst() != null) {
      return;
    }

    final estimatedSize = _estimateSize(track, quality);
    final usedSpace = await _calculateUsedSpace();

    if (usedSpace + estimatedSize > _maxStorageBytes) {
      await _freeSpace(estimatedSize);
    }

    _queue.add(DownloadTask(track: track, quality: quality));
    _processQueue();
  }

  Future<void> _processQueue() async {
    if (kIsWeb || _isProcessing || _queue.isEmpty || _activeDownloads >= _maxConcurrent) return;

    _isProcessing = true;
    final task = _queue.removeAt(0);
    _activeDownloads++;

    _progressSubject.add(DownloadProgress(task.track.id, 0.0, DownloadStatus.started));

    try {
      final streamUrl = await _getStreamUrl(task.track, task.quality);
      if (streamUrl == null) throw Exception('No stream URL available');

      final response = await HttpClient().getUrl(Uri.parse(streamUrl));
      final httpResponse = await response.close();
      final contentLength = httpResponse.contentLength ?? 0;

      final filePath = await _getLocalFilePath(task.track);
      final file = File(filePath);
      await file.create(recursive: true);

      final sink = file.openWrite();
      var received = 0;

      await for (final chunk in httpResponse) {
        sink.add(chunk);
        received += chunk.length;
        final progress = contentLength > 0 ? received / contentLength : 0.0;
        _progressSubject.add(DownloadProgress(task.track.id, progress, DownloadStatus.downloading));
      }

      await sink.flush();
      await sink.close();

      await isar.writeTxn(() async {
        await isar.downloadedTracks.put(DownloadedTrack()
          ..trackId = task.track.id
          ..platform = task.track.platform.name
          ..title = task.track.title
          ..artist = task.track.artistNames
          ..album = task.track.album.title
          ..coverUrl = task.track.album.coverUrl
          ..filePath = filePath
          ..fileSizeBytes = received
          ..durationMs = task.track.durationMs
          ..quality = task.quality
          ..downloadedAt = DateTime.now()
          ..lastPlayedAt = DateTime.now()
          ..playCount = 0
        );
      });

      _progressSubject.add(DownloadProgress(task.track.id, 1.0, DownloadStatus.completed));
    } catch (e) {
      _progressSubject.add(DownloadProgress(task.track.id, 0.0, DownloadStatus.failed, error: e.toString()));
    } finally {
      _activeDownloads--;
      _isProcessing = false;
      _processQueue();
    }
  }

  Future<void> downloadPlaylist(String playlistId, List<UnifiedTrack> tracks, AudioQuality quality) async {
    if (kIsWeb) return;
    for (final track in tracks) {
      await enqueue(track, quality);
    }
  }

  Future<void> deleteDownload(String trackId) async {
    if (kIsWeb) return;
    final track = await isar.downloadedTracks.filter().trackIdEqualTo(trackId).findFirst();
    if (track != null) {
      final file = File(track.filePath);
      if (await file.exists()) {
        await file.delete();
      }
      await isar.writeTxn(() async {
        await isar.downloadedTracks.delete(track.id);
      });
    }
  }

  Future<void> deletePlaylistDownloads(List<String> trackIds) async {
    if (kIsWeb) return;
    for (final trackId in trackIds) {
      await deleteDownload(trackId);
    }
  }

  Future<List<DownloadedTrack>> getAllDownloads() async {
    if (kIsWeb) return [];
    return await isar.downloadedTracks.where().findAll();
  }

  Future<List<DownloadedTrack>> getDownloadsByPlatform(String platform) async {
    if (kIsWeb) return [];
    return await isar.downloadedTracks.filter().platformEqualTo(platform).findAll();
  }

  Future<int> _calculateUsedSpace() async {
    if (kIsWeb) return 0;
    return await isar.downloadedTracks.where().fileSizeBytesProperty().sum() ?? 0;
  }

  Future<void> _freeSpace(int requiredBytes) async {
    if (kIsWeb) return;
    final tracks = await isar.downloadedTracks.where().sortByPlayCount().findAll();

    var freed = 0;
    for (final track in tracks) {
      if (freed >= requiredBytes) break;

      final file = File(track.filePath);
      if (await file.exists()) {
        await file.delete();
        freed += track.fileSizeBytes;
        await isar.writeTxn(() async {
          await isar.downloadedTracks.delete(track.id);
        });
      }
    }
  }

  Future<String?> _getStreamUrl(UnifiedTrack track, AudioQuality quality) async {
    return track.streamUrl;
  }

  int _estimateSize(UnifiedTrack track, AudioQuality quality) {
    final bitrate = quality == AudioQuality.lossless ? 1411 : 320;
    final durationSeconds = track.durationMs / 1000;
    return ((bitrate * 1000 / 8) * durationSeconds).round();
  }

  Future<String> _getLocalFilePath(UnifiedTrack track) async {
    if (kIsWeb) throw UnsupportedError('File paths not supported on web');
    final dir = await getApplicationDocumentsDirectory();
    final platformDir = Directory('${dir.path}/downloads/${track.platform.name}');
    await platformDir.create(recursive: true);

    final safeTitle = track.title.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final ext = track.format == AudioFormat.mp3 ? '.mp3' : '.m4a';
    return '${platformDir.path}/${safeTitle}_${track.id}$ext';
  }

  void dispose() {
    _progressSubject.close();
  }
}

class DownloadTask {
  final UnifiedTrack track;
  final AudioQuality quality;
  DownloadTask({required this.track, required this.quality});
}

class DownloadProgress {
  final String trackId;
  final double progress;
  final DownloadStatus status;
  final String? error;

  DownloadProgress(this.trackId, this.progress, this.status, {this.error});
}

enum DownloadStatus { started, downloading, completed, failed }