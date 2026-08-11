import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_dimensions.dart';

class AlbumArt extends StatelessWidget {
  final String? url;
  final double size;
  final double borderRadius;
  final BoxFit fit;
  final Color? placeholderColor;

  const AlbumArt({
    required this.url,
    required this.size,
    this.borderRadius = AppDimensions.radiusS,
    this.fit = BoxFit.cover,
    this.placeholderColor,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: url == null || url!.isEmpty
            ? _buildPlaceholder(context, colorScheme)
            : Image.network(
                url!,
                width: size,
                height: size,
                fit: fit,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const Center(
                    child: SizedBox(
                      width: AppDimensions.iconSizeM,
                      height: AppDimensions.iconSizeM,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return _buildPlaceholder(context, colorScheme);
                },
              ),
      ),
    );
  }

  Widget _buildPlaceholder(BuildContext context, ColorScheme colorScheme) {
    return Container(
      width: size,
      height: size,
      color: placeholderColor ?? colorScheme.surfaceContainerHighest,
      child: Icon(
        Icons.music_note,
        size: size * 0.4,
        color: colorScheme.onSurfaceVariant,
      ),
    );
  }
}
