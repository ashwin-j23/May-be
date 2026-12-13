import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'adaptive_theme_provider.dart';

class VisualizerEffect extends ConsumerStatefulWidget {
  final List<double>? audioData;
  final double animationSpeed;

  const VisualizerEffect({
    this.audioData,
    this.animationSpeed = 1.0,
    super.key,
  });

  @override
  ConsumerState<VisualizerEffect> createState() => _VisualizerEffectState();
}

class _VisualizerEffectState extends ConsumerState<VisualizerEffect>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (3000 / widget.animationSpeed).round()),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final secondaryColor = Theme.of(context).colorScheme.secondary;

    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: AudioVisualizerPainter(
          audioData: widget.audioData ?? _generateMockData(),
          primaryColor: primaryColor,
          secondaryColor: secondaryColor,
          animation: _controller,
        ),
      ),
    );
  }

  List<double> _generateMockData() {
    return List.generate(64, (i) => (i % 7 / 7).clamp(0.1, 1.0));
  }
}

class AudioVisualizerPainter extends CustomPainter {
  final List<double> audioData;
  final Color primaryColor;
  final Color secondaryColor;
  final Animation<double> animation;

  AudioVisualizerPainter({
    required this.audioData,
    required this.primaryColor,
    required this.secondaryColor,
    required this.animation,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [primaryColor, secondaryColor],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final barWidth = size.width / audioData.length;
    final barSpacing = barWidth * 0.2;

    for (int i = 0; i < audioData.length; i++) {
      final barHeight = audioData[i] * size.height * 0.8;
      final x = i * barWidth + barSpacing / 2;
      final y = size.height - barHeight;

      // Animated glow effect
      final glowRadius = barHeight * 0.3;
      final glowPaint = Paint()
        ..color = primaryColor.withValues(alpha: 0.3)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, glowRadius);

      canvas.drawRect(
        Rect.fromLTWH(x, y, barWidth - barSpacing, barHeight),
        paint,
      );
      canvas.drawRect(
        Rect.fromLTWH(x, y, barWidth - barSpacing, barHeight),
        glowPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class CircularVisualizer extends ConsumerStatefulWidget {
  final List<double>? audioData;
  final double animationSpeed;

  const CircularVisualizer({
    this.audioData,
    this.animationSpeed = 1.0,
    super.key,
  });

  @override
  ConsumerState<CircularVisualizer> createState() => _CircularVisualizerState();
}

class _CircularVisualizerState extends ConsumerState<CircularVisualizer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (3000 / widget.animationSpeed).round()),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(adaptiveThemeProvider);
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(200, 200),
        painter: CircularVisualizerPainter(
          audioData: widget.audioData ??
              List.generate(64, (i) => (i % 7 / 7).clamp(0.1, 1.0)),
          primaryColor: theme.primaryColor,
          secondaryColor: theme.colorScheme.secondary,
          animation: _controller,
        ),
      ),
    );
  }
}

class CircularVisualizerPainter extends CustomPainter {
  final List<double> audioData;
  final Color primaryColor;
  final Color secondaryColor;
  final Animation<double> animation;

  CircularVisualizerPainter({
    required this.audioData,
    required this.primaryColor,
    required this.secondaryColor,
    required this.animation,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 20;

    for (int i = 0; i < audioData.length; i++) {
      final angle = (i / audioData.length) * 2 * 3.14159;
      final barLength = audioData[i] * radius * 0.6;
      final innerRadius = radius * 0.4;

      final start = Offset(
        center.dx + (innerRadius * cos(angle)),
        center.dy + (innerRadius * sin(angle)),
      );
      final end = Offset(
        center.dx + ((innerRadius + barLength) * cos(angle)),
        center.dy + ((innerRadius + barLength) * sin(angle)),
      );

      final paint = Paint()
        ..color =
            Color.lerp(primaryColor, secondaryColor, i / audioData.length)!
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(start, end, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
