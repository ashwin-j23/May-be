import 'package:flutter/material.dart';
import '../../models/platform.dart';
import '../../constants/app_dimensions.dart';
import '../../constants/app_colors.dart';

class PlatformIcon extends StatelessWidget {
  final Platform platform;
  final double size;
  final bool showLabel;

  const PlatformIcon({
    required this.platform,
    this.size = AppDimensions.iconSizeM,
    this.showLabel = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    switch (platform) {
      case Platform.spotify:
        return _buildIcon(
          icon: Icons.play_circle_filled,
          color: const Color(0xFF1DB954),
          label: 'Spotify',
        );
      case Platform.youtubeMusic:
        return _buildIcon(
          icon: Icons.play_circle_filled,
          color: const Color(0xFFFF0000),
          label: 'YouTube Music',
        );
      case Platform.appleMusic:
        return _buildIcon(
          icon: Icons.play_circle_filled,
          color: const Color(0xFFFC3C44),
          label: 'Apple Music',
        );
      case Platform.unknown:
        return _buildIcon(
          icon: Icons.help_outline,
          color: AppColors.accent,
          label: 'Unknown',
        );
    }
  }

  Widget _buildIcon({
    required IconData icon,
    required Color color,
    required String label,
  }) {
    if (!showLabel) {
      return Icon(icon, size: size, color: color);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: size, color: color),
        const SizedBox(width: AppDimensions.paddingXS),
        Text(
          label,
          style: TextStyle(fontSize: size * 0.7, color: color),
        ),
      ],
    );
  }
}
