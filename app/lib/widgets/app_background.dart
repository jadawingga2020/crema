import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.bg,
      child: Stack(
        children: [
          Positioned(
            top: -220,
            left: -160,
            child: _Glow(
              size: 480,
              color: AppColors.amber.withValues(alpha: 0.10),
            ),
          ),
          Positioned(
            top: 120,
            right: -200,
            child: _Glow(
              size: 440,
              color: AppColors.amberDeep.withValues(alpha: 0.10),
            ),
          ),
          Positioned(
            bottom: -280,
            left: -140,
            child: _Glow(
              size: 560,
              color: const Color(0xFF33200F).withValues(alpha: 0.55),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _GrainPainter())),
          ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

class _GrainPainter extends CustomPainter {
  const _GrainPainter();

  static final List<Offset> _dots = () {
    final rnd = math.Random(7);
    return List.generate(620, (_) => Offset(rnd.nextDouble(), rnd.nextDouble()));
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.018);
    for (final d in _dots) {
      canvas.drawCircle(
        Offset(d.dx * size.width, d.dy * size.height),
        0.7,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
