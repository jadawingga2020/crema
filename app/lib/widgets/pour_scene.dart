import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/localization.dart';
import '../theme/app_theme.dart';

/// A small espresso stage: a portafilter basket dripping coffee into a glass.
///
/// The pour animates only while [active] is true. The glass fills according to
/// [progress] and keeps its final level when [done] is true.
class PourScene extends StatefulWidget {
  const PourScene({
    super.key,
    required this.active,
    required this.done,
    required this.progress,
    required this.flow,
    this.width = 140,
    this.height = 176,
  });

  final bool active;
  final bool done;
  final double progress;
  final double flow;
  final double width;
  final double height;

  @override
  State<PourScene> createState() => _PourSceneState();
}

class _PourSceneState extends State<PourScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pour = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1450),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant PourScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _sync();
  }

  void _sync() {
    if (widget.active) {
      if (!_pour.isAnimating) _pour.repeat();
    } else {
      if (_pour.isAnimating) _pour.stop();
      _pour.value = 0;
    }
  }

  @override
  void dispose() {
    _pour.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Semantics(
      label: widget.active
          ? s.espressoExtracting
          : widget.done
              ? s.espressoComplete
              : s.espressoBasketReady,
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _pour,
            builder: (context, _) => CustomPaint(
              painter: _PourPainter(
                active: widget.active,
                done: widget.done,
                progress: widget.progress,
                flow: widget.flow,
                t: _pour.value,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PourPainter extends CustomPainter {
  _PourPainter({
    required this.active,
    required this.done,
    required this.progress,
    required this.flow,
    required this.t,
  });

  final bool active;
  final bool done;
  final double progress;
  final double flow;
  final double t;

  static const _metal = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFFD6CBBB),
      Color(0xFF9C8F7E),
      Color(0xFF64594D),
      Color(0xFF8D8070),
    ],
    stops: [0, 0.34, 0.8, 1],
  );

  static const _espresso = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF8A5426), Color(0xFF5A3016), Color(0xFF2A140A)],
  );

  static const _crema = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFE7BB7E), Color(0xFFC08248)],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.46;

    final rimY = h * 0.15;
    final basketBottom = h * 0.355;
    final rimHalf = w * 0.275;
    final bottomHalf = rimHalf * 0.82;
    final spoutY = basketBottom + h * 0.008;
    final spoutTipY = spoutY + h * 0.042;

    final cupTop = h * 0.555;
    final cupBottom = h * 0.93;
    final cupHalfTop = w * 0.205;
    final cupHalfBottom = w * 0.174;
    final innerTop = cupTop + 9;
    final innerBottom = cupBottom - 7;
    final fill = progress.clamp(0.0, 1.0);
    final surfaceY = innerBottom - (innerBottom - innerTop) * fill;
    final spoutXs = [cx - w * 0.09, cx + w * 0.09];

    _paintGlow(canvas, w, h);
    _paintSaucer(canvas, cx, cupBottom, w, h);
    _paintHandle(canvas, w, cx, rimY, rimHalf);
    _paintBasket(
      canvas,
      cx: cx,
      rimY: rimY,
      rimHalf: rimHalf,
      bottomHalf: bottomHalf,
      basketBottom: basketBottom,
      spoutY: spoutY,
      spoutTipY: spoutTipY,
      w: w,
    );
    _paintCup(
      canvas,
      cx: cx,
      cupTop: cupTop,
      cupBottom: cupBottom,
      cupHalfTop: cupHalfTop,
      cupHalfBottom: cupHalfBottom,
      surfaceY: surfaceY,
      fill: fill,
      w: w,
    );

    if (active) {
      _paintPour(
        canvas,
        cx: cx,
        spoutXs: spoutXs,
        spoutTipY: spoutTipY,
        cupTop: cupTop,
        surfaceY: surfaceY,
        fill: fill,
      );
    }
  }

  void _paintGlow(Canvas canvas, double w, double h) {
    final center = Offset(w * 0.5, h * 0.56);
    final rect = Rect.fromCircle(center: center, radius: w * 0.62);
    final color = done ? AppColors.good : AppColors.amber;
    canvas.drawCircle(
      center,
      w * 0.62,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: active ? 0.16 : done ? 0.10 : 0.045),
            Colors.transparent,
          ],
        ).createShader(rect),
    );
  }

  void _paintSaucer(Canvas canvas, double cx, double cupBottom, double w, double h) {
    final rect = Rect.fromCenter(
      center: Offset(cx, cupBottom + h * 0.012),
      width: w * 0.52,
      height: h * 0.044,
    );
    canvas.drawOval(
      rect,
      Paint()..color = Colors.black.withValues(alpha: 0.20),
    );
    canvas.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.10),
    );
  }

  void _paintHandle(
    Canvas canvas,
    double w,
    double cx,
    double rimY,
    double rimHalf,
  ) {
    final start = Offset(cx + rimHalf - 7, rimY + 9);
    final end = Offset(w - 5, rimY + 6);
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = const Color(0xFF4A3626)
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      start + const Offset(0, -2),
      end + const Offset(-2, -2),
      Paint()
        ..color = const Color(0x66B08A60)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
    final collar = RRect.fromRectAndRadius(
      Rect.fromCenter(center: start, width: 9, height: 15),
      const Radius.circular(3),
    );
    canvas.drawRRect(collar, Paint()..color = const Color(0xFF8A7C6C));
    canvas.drawRRect(
      collar,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.16),
    );
  }

  void _paintBasket(
    Canvas canvas, {
    required double cx,
    required double rimY,
    required double rimHalf,
    required double bottomHalf,
    required double basketBottom,
    required double spoutY,
    required double spoutTipY,
    required double w,
  }) {
    final bodyRect = Rect.fromLTRB(
      cx - rimHalf,
      rimY,
      cx + rimHalf,
      basketBottom,
    );
    final body = Path()
      ..moveTo(cx - rimHalf, rimY)
      ..lineTo(cx - rimHalf + w * 0.012, rimY + 2)
      ..lineTo(cx - bottomHalf, basketBottom - 5)
      ..quadraticBezierTo(
        cx - bottomHalf,
        basketBottom,
        cx - bottomHalf + 5,
        basketBottom,
      )
      ..lineTo(cx + bottomHalf - 5, basketBottom)
      ..quadraticBezierTo(
        cx + bottomHalf,
        basketBottom,
        cx + bottomHalf,
        basketBottom - 5,
      )
      ..lineTo(cx + rimHalf - w * 0.012, rimY + 2)
      ..close();

    canvas.drawPath(
      body,
      Paint()..shader = _metal.createShader(bodyRect),
    );
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = Colors.white.withValues(alpha: 0.16),
    );

    // Soft vertical highlight down the left side of the steel.
    final highlight = Path()
      ..moveTo(cx - rimHalf + 5, rimY + 5)
      ..lineTo(cx - bottomHalf + 4, basketBottom - 4);
    canvas.drawPath(
      highlight,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.18),
    );

    // Top rim and coffee bed.
    final rimRect = Rect.fromCenter(
      center: Offset(cx, rimY),
      width: rimHalf * 2,
      height: 11,
    );
    canvas.drawOval(rimRect, Paint()..color = const Color(0xFF2D2721));
    final openingRect = Rect.fromCenter(
      center: Offset(cx, rimY),
      width: rimHalf * 2 - 4,
      height: 9,
    );
    canvas.drawOval(
      openingRect,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF3C2716), Color(0xFF190F08)],
        ).createShader(openingRect),
    );
    for (var i = 0; i < 7; i++) {
      final angle = i * 2.399;
      final spread = 0.28 + (i % 3) / 3 * 0.42;
      canvas.drawCircle(
        Offset(
          cx + math.cos(angle) * rimHalf * 0.62 * spread,
          rimY + math.sin(angle) * 2.3,
        ),
        0.7,
        Paint()..color = const Color(0x77180E08),
      );
    }
    canvas.drawOval(
      rimRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.30),
    );

    // Twin spouts.
    for (final dx in [-w * 0.09, w * 0.09]) {
      final sx = cx + dx;
      final spout = Path()
        ..moveTo(sx - w * 0.031, spoutY - 2)
        ..lineTo(sx + w * 0.031, spoutY - 2)
        ..lineTo(sx + w * 0.017, spoutTipY)
        ..quadraticBezierTo(sx, spoutTipY + 2, sx - w * 0.017, spoutTipY)
        ..close();
      final spoutRect = Rect.fromLTRB(
        sx - w * 0.031,
        spoutY - 2,
        sx + w * 0.031,
        spoutTipY + 2,
      );
      canvas.drawPath(
        spout,
        Paint()..shader = _metal.createShader(spoutRect),
      );
      canvas.drawPath(
        spout,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.black.withValues(alpha: 0.24),
      );
    }
  }

  void _paintCup(
    Canvas canvas, {
    required double cx,
    required double cupTop,
    required double cupBottom,
    required double cupHalfTop,
    required double cupHalfBottom,
    required double surfaceY,
    required double fill,
    required double w,
  }) {
    final body = Path()
      ..moveTo(cx - cupHalfTop, cupTop)
      ..lineTo(cx - cupHalfBottom, cupBottom - 8)
      ..quadraticBezierTo(
        cx - cupHalfBottom,
        cupBottom,
        cx - cupHalfBottom + 8,
        cupBottom,
      )
      ..lineTo(cx + cupHalfBottom - 8, cupBottom)
      ..quadraticBezierTo(
        cx + cupHalfBottom,
        cupBottom,
        cx + cupHalfBottom,
        cupBottom - 8,
      )
      ..lineTo(cx + cupHalfTop, cupTop)
      ..close();

    final glassRect = Rect.fromLTRB(
      cx - cupHalfTop,
      cupTop,
      cx + cupHalfTop,
      cupBottom,
    );
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.075),
            Colors.white.withValues(alpha: 0.018),
          ],
        ).createShader(glassRect),
    );

    if (fill > 0.01) {
      canvas.save();
      canvas.clipPath(body);

      final liquidRect = Rect.fromLTRB(
        cx - cupHalfTop,
        surfaceY,
        cx + cupHalfTop,
        cupBottom,
      );
      canvas.drawRect(
        liquidRect,
        Paint()..shader = _espresso.createShader(liquidRect),
      );

      final cremaRect = Rect.fromLTRB(
        cx - cupHalfTop,
        surfaceY,
        cx + cupHalfTop,
        surfaceY + 5,
      );
      canvas.drawRect(
        cremaRect,
        Paint()..shader = _crema.createShader(cremaRect),
      );

      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, surfaceY),
          width: cupHalfTop * 2 - 2,
          height: 7,
        ),
        Paint()..color = const Color(0xFFCE9455),
      );

      final swirl = Path()
        ..moveTo(cx - cupHalfTop * 0.50, surfaceY + 0.6)
        ..quadraticBezierTo(
          cx,
          surfaceY - 2.0,
          cx + cupHalfTop * 0.55,
          surfaceY + 1.0,
        );
      canvas.drawPath(
        swirl,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = Colors.white.withValues(alpha: 0.18),
      );

      canvas.restore();
    }

    final lipRect = Rect.fromCenter(
      center: Offset(cx, cupTop),
      width: cupHalfTop * 2,
      height: 8,
    );
    canvas.drawOval(
      lipRect,
      Paint()..color = Colors.white.withValues(alpha: 0.025),
    );
    canvas.drawOval(
      lipRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = Colors.white.withValues(alpha: 0.18),
    );
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..color = Colors.white.withValues(alpha: 0.16),
    );

    final reflection = Path()
      ..moveTo(cx - cupHalfTop + 4, cupTop + 8)
      ..quadraticBezierTo(
        cx - cupHalfTop + 1,
        cupTop + (cupBottom - cupTop) * 0.55,
        cx - cupHalfBottom + 5,
        cupBottom - 12,
      );
    canvas.drawPath(
      reflection,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.07),
    );
  }

  void _paintPour(
    Canvas canvas, {
    required double cx,
    required List<double> spoutXs,
    required double spoutTipY,
    required double cupTop,
    required double surfaceY,
    required double fill,
  }) {
    final targetY = math.max(surfaceY, cupTop + 9);
    final intensity = 0.45 + flow.clamp(0.0, 3.0) / 3.0 * 0.55;

    for (var i = 0; i < spoutXs.length; i++) {
      final x = spoutXs[i];
      final sway = math.sin(t * math.pi * 2 + i * math.pi) * 1.3;

      if (flow > 0.12) {
        final mid = (spoutTipY + targetY) / 2;
        final path = Path()
          ..moveTo(x, spoutTipY)
          ..cubicTo(
            x + sway,
            mid - 6,
            x - sway,
            mid + 6,
            x + sway * 0.4,
            targetY,
          );
        final streamRect = Rect.fromLTRB(x - 4, spoutTipY, x + 4, targetY);
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2 + intensity * 0.9
            ..strokeCap = StrokeCap.round
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFFF1C88E).withValues(alpha: 0.72 * intensity),
                const Color(0xFFB06B31).withValues(alpha: 0.52 * intensity),
              ],
            ).createShader(streamRect),
        );
      }

      for (var d = 0; d < 4; d++) {
        final p = (t + d / 4 + i * 0.13) % 1.0;
        final y = spoutTipY + 2 + p * (targetY - spoutTipY - 4);
        final opacity = math.sin(p * math.pi);
        final dx = math.sin(p * math.pi * 3 + d + i) * 1.3;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x + dx, y),
            width: 2.4,
            height: 5.2,
          ),
          Paint()
            ..color = const Color(0xFFE3A967).withValues(alpha: 0.82 * opacity),
        );
      }
    }

    if (fill > 0.08) {
      for (var i = 0; i < 2; i++) {
        final p = (t + i * 0.5) % 1.0;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx, surfaceY),
            width: 10 + p * 20,
            height: 3 + p * 3,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = Colors.white.withValues(alpha: 0.10 * (1 - p)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PourPainter old) =>
      old.active != active ||
      old.done != done ||
      old.progress != progress ||
      old.flow != flow ||
      old.t != t;
}
