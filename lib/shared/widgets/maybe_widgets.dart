import 'package:flutter/material.dart';

import '../models/platform.dart';
import '../theme/app_theme.dart';
import '../theme/maybe_colors.dart';
import 'optimized_image.dart';

/// Gradient used when a cover is missing or still loading. Seeded by [seed]
/// so the same playlist always gets the same colours.
LinearGradient placeholderGradient(String seed) {
  const pairs = [
    [Color(0xFFF2A65A), Color(0xFF5A2418)],
    [Color(0xFF3B4CCA), Color(0xFF0F1640)],
    [Color(0xFF6E8B7C), Color(0xFF1F2E28)],
    [Color(0xFFB79CFF), Color(0xFF2C2150)],
    [Color(0xFFFF7A6B), Color(0xFF4A1A16)],
    [Color(0xFF7CC4B0), Color(0xFF20413A)],
  ];
  final pick = pairs[seed.hashCode.abs() % pairs.length];
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: pick,
  );
}

/// Square (or circular) cover art with a seeded gradient fallback.
class CoverArt extends StatelessWidget {
  final String? url;
  final String seed;
  final double size;
  final double radius;
  final bool circle;
  final Widget? overlay;

  const CoverArt({
    super.key,
    required this.url,
    required this.seed,
    required this.size,
    this.radius = 12,
    this.circle = false,
    this.overlay,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = DecoratedBox(
      decoration: BoxDecoration(gradient: placeholderGradient(seed)),
      child: const SizedBox.expand(),
    );
    final hasUrl =
        url != null && url!.isNotEmpty && !url!.contains('placeholder');
    final image = hasUrl
        ? OptimizedNetworkImage(
            imageUrl: url!,
            width: size,
            height: size,
            fit: BoxFit.cover,
            placeholder: fallback,
            errorWidget: (_, __, ___) => fallback,
          )
        : fallback;

    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(circle ? size / 2 : radius),
        child: Stack(
          fit: StackFit.expand,
          children: [image, if (overlay != null) overlay!],
        ),
      ),
    );
  }
}

/// Small coloured dot that says which service an item comes from.
class ServiceDot extends StatelessWidget {
  final Platform platform;
  final double size;
  const ServiceDot(this.platform, {super.key, this.size = 8});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: MaybeColors.platformName(platform),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: MaybeColors.forPlatform(platform),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

/// Mono pill such as "Spotify · 320 kbps".
class MetaPill extends StatelessWidget {
  final String label;
  final Color? tint;
  const MetaPill(this.label, {super.key, this.tint});

  @override
  Widget build(BuildContext context) {
    final color = tint ?? MaybeColors.paper;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: tint == null ? 0.1 : 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          style: MaybeText.meta.copyWith(
            color: tint == null
                ? MaybeColors.paperDim
                : Color.lerp(tint, Colors.white, 0.45),
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// Large serif title used at the top of each tab.
class ScreenHeader extends StatelessWidget {
  final String title;
  final String? eyebrow;
  final List<Widget> actions;
  const ScreenHeader(
      {super.key, required this.title, this.eyebrow, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[
                  Text(eyebrow!.toUpperCase(), style: MaybeText.eyebrow),
                  const SizedBox(height: 4),
                ],
                Semantics(
                    header: true,
                    child: Text(title, style: MaybeText.screenTitle)),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Section title with an optional trailing action.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  const SectionHeader(this.title, {super.key, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 8, 10),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
          ),
          if (actionLabel != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

/// Round outlined icon button, 44 px, used in headers.
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  const RoundIconButton(
      {super.key, required this.icon, required this.tooltip, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(
        fixedSize: const Size(44, 44),
        side: const BorderSide(color: MaybeColors.chipBorder),
        backgroundColor: MaybeColors.fill,
      ),
    );
  }
}

/// Friendly empty state with an optional action.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text(title, style: text.headlineMedium, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(message,
              style: text.bodyMedium?.copyWith(color: MaybeColors.muted),
              textAlign: TextAlign.center),
          if (actionLabel != null) ...[
            const SizedBox(height: 20),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// "May~be" wordmark in the serif face, the tilde in the accent colour.
class MaybeWordmark extends StatelessWidget {
  final bool compact;
  final double size;
  const MaybeWordmark({super.key, this.compact = false, this.size = 28});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: 'May be',
      child: ExcludeSemantics(
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: compact ? 'M' : 'May'),
            TextSpan(text: '~', style: TextStyle(color: accent)),
            if (!compact) const TextSpan(text: 'be'),
          ]),
          style: TextStyle(
              fontFamily: MaybeFonts.serif,
              fontSize: size,
              color: MaybeColors.paper,
              letterSpacing: -0.4),
        ),
      ),
    );
  }
}
