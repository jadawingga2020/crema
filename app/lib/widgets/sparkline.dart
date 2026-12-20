import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/shot.dart';

class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.samples,
    this.height = 26,
    this.color = const Color(0xFFE9A24A),
  });

  final List<FlowSample> samples;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (samples.length < 2) return SizedBox(height: height);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparkPainter(samples: samples, color: color),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({required this.samples, required this.color});

  final List<FlowSample> samples;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final maxT = samples.last.t;
    double maxV = 0;
    for (final s in samples) {
      maxV = math.max(maxV, s.flow);
    }
    if (maxT <= 0 || maxV <= 0) return;

    final path = Path();
    final fill = Path();
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      final x = (s.t / maxT) * size.width;
      final y = size.height - (s.flow / maxV) * (size.height - 3) - 1.5;
      if (i == 0) {
        path.moveTo(x, y);
        fill.moveTo(x, size.height);
        fill.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fill.lineTo(x, y);
      }
    }
    fill.lineTo(size.width, size.height);
    fill.close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.8),
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) =>
      old.samples != samples || old.color != color;
}
