import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show PlatformInt64Util;
import '../../shared/models/unified.dart';
import '../../shared/utils/logger.dart';
import '../platform/platform_adapter_factory.dart';
import '../../src/rust/api/playback.dart' as rs;
import '../native/convert.dart';
import '../native/maybe_core.dart';

class QualitySelector {
  static const _qualityTiers = <AudioQualityConfig>[
    AudioQualityConfig(
        name: 'LOSSLESS', bitrate: 1411, formats: ['flac', 'alac']),
    AudioQualityConfig(
        name: 'VERY_HIGH', bitrate: 320, formats: ['mp3', 'aac', 'mp4']),
    AudioQualityConfig(name: 'HIGH', bitrate: 256, formats: ['aac']),
    AudioQualityConfig(name: 'MEDIUM', bitrate: 128, formats: ['aac', 'mp3']),
  ];

  final PlatformAdapterFactory _adapterFactory;

  QualitySelector([PlatformAdapterFactory? adapterFactory])
      : _adapterFactory = adapterFactory ?? PlatformAdapterFactory();

  Future<StreamConfig> selectBestStream(
    UnifiedTrack track,
    UserSubscriptionTier userTier, {
    AudioQuality preferredQuality = AudioQuality.lossless,
  }) async {
    try {
      final adapter = PlatformAdapterFactory.getAdapter(track.platform);
      if (adapter == null) {
        AudioLogger.w('No adapter found for ${track.platform}');
        return _fallbackStreamConfig(track);
      }

      final streamConfig = await adapter.getStreamUrl(track, preferredQuality);

      if (streamConfig.streams != null &&
          streamConfig.streams!.isNotEmpty &&
          MaybeCore.isReady) {
        // Same ranking in the Rust core (`rust/src/core/quality.rs`).
        final best = RustConvert.streamFrom(rs.selectBestStream(
          config: RustConvert.stream(streamConfig),
          tier: RustConvert.tier(userTier),
        ));
        AudioLogger.i(
            'Selected best stream: ${best.bitrate}kbps ${best.format}');
        return best;
      }

      if (streamConfig.streams != null && streamConfig.streams!.isNotEmpty) {
        final availableStreams = streamConfig.streams!;

        final tierFiltered = availableStreams.where((stream) {
          if (userTier == UserSubscriptionTier.premium) return true;
          return stream.bitrate <= 160;
        }).toList();

        final pool =
            tierFiltered.isEmpty ? List.of(availableStreams) : tierFiltered;

        pool.sort((a, b) {
          final bitrateDiff = b.bitrate - a.bitrate;
          if (bitrateDiff != 0) return bitrateDiff;

          const formatPriority = <String, int>{
            'flac': 0,
            'alac': 1,
            'mp3': 2,
            'aac': 3,
            'mp4': 4,
          };

          final aPriority = formatPriority[a.format] ?? 999;
          final bPriority = formatPriority[b.format] ?? 999;
          return aPriority - bPriority;
        });

        final best = pool.first;
        AudioLogger.i(
            'Selected best stream: ${best.bitrate}kbps ${best.format}');

        return StreamConfig(
          url: best.url,
          bitrate: best.bitrate,
          format: best.format,
          expiresAt: streamConfig.expiresAt,
          streams: streamConfig.streams,
        );
      }

      return streamConfig;
    } catch (e, stackTrace) {
      AudioLogger.e('Quality selection failed',
          error: e, stackTrace: stackTrace);
      return _fallbackStreamConfig(track);
    }
  }

  StreamConfig _fallbackStreamConfig(UnifiedTrack track) {
    return StreamConfig(
      url: track.streamUrl ?? '',
      bitrate: track.bitrate,
      format: track.format.name,
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    );
  }

  AudioQuality getPreferredQuality(UserSubscriptionTier tier) {
    switch (tier) {
      case UserSubscriptionTier.premium:
        return AudioQuality.lossless;
      case UserSubscriptionTier.free:
        return AudioQuality.high;
    }
  }

  Future<StreamConfig> selectBestStreamForTrack(
    UnifiedTrack track,
    UserSubscriptionTier tier, {
    AudioQuality preferredQuality = AudioQuality.lossless,
  }) async {
    return selectBestStream(track, tier, preferredQuality: preferredQuality);
  }

  Future<StreamConfig> getNextQualityStream(
    UnifiedTrack track,
    UserSubscriptionTier tier, {
    required AudioQuality currentQuality,
  }) async {
    if (MaybeCore.isReady) {
      final next = RustConvert.qualityFrom(
          rs.nextQuality(current: RustConvert.quality(currentQuality)));
      return selectBestStream(track, tier, preferredQuality: next);
    }
    final qualities = [
      AudioQuality.lossless,
      AudioQuality.veryHigh,
      AudioQuality.high,
      AudioQuality.medium,
    ];

    final currentIndex = qualities.indexOf(currentQuality);
    final nextIndex = (currentIndex + 1).clamp(0, qualities.length - 1);
    final nextQuality = qualities[nextIndex];

    return selectBestStream(track, tier, preferredQuality: nextQuality);
  }

  bool isStreamUrlExpired(StreamConfig config) {
    final now = DateTime.now();
    if (MaybeCore.isReady) {
      return rs.isStreamExpired(
        config: RustConvert.stream(config),
        nowMs: PlatformInt64Util.from(now.millisecondsSinceEpoch),
      );
    }
    final expiresAt = config.expiresAt;
    final buffer = const Duration(minutes: 5);

    return now.isAfter(expiresAt.subtract(buffer));
  }
}
