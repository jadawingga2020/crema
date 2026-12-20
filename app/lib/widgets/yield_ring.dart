import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class YieldRing extends StatefulWidget {
  const YieldRing({
    super.key,
    required this.progress,
    required this.active,
    required this.targetReached,
    required this.child,
    this.size = 316,
  });

  final double progress;
  final bool active;
  final bool targetReached;
  final Widget child;
  final double size;

  @override
  State<YieldRing> createState() => _YieldRingState();
}

class _YieldRingState extends State<YieldRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant YieldRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!widget.active && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (context, _) => CustomPaint(
                  painter: _RingPainter(
                    progress: widget.progress,
                    active: widget.active,
                    targetReached: widget.targetReached,
                    pulse: _pulse.value,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(58),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.active,
    required this.targetReached,
    required this.pulse,
  });

  final double progress;
  final bool active;
  final bool targetReached;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 26;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // soft inner disc
    final discPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          (targetReached ? AppColors.good : AppColors.amber)
              .withValues(alpha: 0.055),
          Colors.transparent,
        ],
      ).createShader(rect);
    canvas.drawCircle(center, radius - 14, discPaint);

    // tick marks
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 72; i++) {
      final angle = (i / 72) * math.pi * 2 - math.pi / 2;
      final outer = radius - 21;
      final inner = outer - (i % 6 == 0 ? 5 : 2.5);
      canvas.drawLine(
        center + Offset(math.cos(angle), math.sin(angle)) * inner,
        center + Offset(math.cos(angle), math.sin(angle)) * outer,
        tickPaint,
      );
    }

    // track
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.055);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, track);

    if (progress <= 0.001) {
      // resting dot at 12 o'clock
      final dot = center + Offset(0, -radius);
      canvas.drawCircle(
        dot,
        8,
        Paint()
          ..color = AppColors.amber.withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawCircle(dot, 3.4, Paint()..color = AppColors.amber);
      return;
    }

    final colors = targetReached
        ? const [Color(0xFFD9EBCB), Color(0xFFA3C795), Color(0xFF79A66E)]
        : const [Color(0xFFF8D199), Color(0xFFE9A24A), Color(0xFFC1722D)];

    final sweep = math.pi * 2 * progress.clamp(0.0, 1.0);

    // glow
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13 + pulse * 5
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9)
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: colors
            .map((c) => c.withValues(alpha: 0.30 + pulse * 0.12))
            .toList(),
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, glow);

    // progress
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: colors,
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, arc);

    // leading dot
    final angle = -math.pi / 2 + sweep;
    final tip = center + Offset(math.cos(angle), math.sin(angle)) * radius;
    canvas.drawCircle(
      tip,
      11,
      Paint()
        ..color = (targetReached ? AppColors.good : AppColors.amber)
            .withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(tip, 4.6, Paint()..color = AppColors.cream);
    canvas.drawCircle(
      tip,
      4.6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = (targetReached ? AppColors.good : AppColors.amberDeep)
            .withValues(alpha: 0.65),
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress ||
      old.active != active ||
      old.targetReached != targetReached ||
      old.pulse != pulse;
}
