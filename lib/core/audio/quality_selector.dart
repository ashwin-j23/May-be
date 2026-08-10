import '../../shared/models/unified.dart';
import 'platform_adapter.dart';

class QualitySelector {
  static const _qualityTiers = <AudioQualityConfig>[
    AudioQualityConfig(name: 'LOSSLESS', bitrate: 1411, formats: ['flac', 'alac']),
    AudioQualityConfig(name: 'VERY_HIGH', bitrate: 320, formats: ['mp3', 'aac', 'mp4']),
    AudioQualityConfig(name: 'HIGH', bitrate: 256, formats: ['aac']),
    AudioQualityConfig(name: 'MEDIUM', bitrate: 128, formats: ['aac', 'mp3']),
  ];

  Future<StreamConfig> selectBestStream(
    PlatformAdapter adapter,
    UnifiedTrack track,
    UserSubscriptionTier userTier,
    AudioQuality preferredQuality,
  ) async {
    final streamConfig = await adapter.getStreamUrl(track, preferredQuality);
    
    // If we have multiple stream options, filter by quality
    if (streamConfig.streams != null && streamConfig.streams!.isNotEmpty) {
      final availableStreams = streamConfig.streams!;

      final tierFiltered = availableStreams.where((stream) {
        if (userTier == UserSubscriptionTier.premium) return true;
        return stream.bitrate <= 160;
      }).toList();

      if (tierFiltered.isEmpty) {
        return streamConfig;
      }

      tierFiltered.sort((a, b) {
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

      final best = tierFiltered.first;
      return StreamConfig(
        url: best.url,
        bitrate: best.bitrate,
        format: best.format,
        expiresAt: streamConfig.expiresAt,
      );
    }

    return streamConfig;
  }

  AudioQuality getPreferredQuality(UserSubscriptionTier tier) {
    switch (tier) {
      case UserSubscriptionTier.premium:
        return AudioQuality.lossless;
      case UserSubscriptionTier.free:
        return AudioQuality.high;
    }
  }
}