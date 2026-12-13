import 'package:flutter/material.dart';
import '../models/track.dart';
import '../constants/app_dimensions.dart';
import 'album_art.dart';
import 'platform_icon.dart';
import '../utils/date_formatter.dart';

class SongTile extends StatelessWidget {
  final UnifiedTrack track;
  final VoidCallback? onTap;
  final VoidCallback? onMoreTap;
  final bool showPlatform;
  final bool showDuration;

  const SongTile({
    required this.track,
    this.onTap,
    this.onMoreTap,
    this.showPlatform = true,
    this.showDuration = true,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimensions.radiusS),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.paddingM,
          vertical: AppDimensions.paddingXS,
        ),
        child: Row(
          children: [
            AlbumArt(
              url: track.album.coverUrl,
              size: AppDimensions.albumArtSmall,
              borderRadius: AppDimensions.radiusS,
            ),
            const SizedBox(width: AppDimensions.paddingM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: AppDimensions.maxLinesSongTitle.toInt(),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppDimensions.paddingXS / 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          track.artistNames,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          maxLines: AppDimensions.maxLinesArtistName.toInt(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (showPlatform) ...[
                        const SizedBox(width: AppDimensions.paddingXS),
                        PlatformIcon(
                          platform: track.platform,
                          size: AppDimensions.iconSizeS,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (showDuration) ...[
              Text(
                DateFormatter.formatDurationShort(track.durationMs),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: AppDimensions.paddingS),
            ],
            if (onMoreTap != null)
              IconButton(
                icon:
                    const Icon(Icons.more_vert, size: AppDimensions.iconSizeM),
                onPressed: onMoreTap,
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
      ),
    );
  }
}
