import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'espresso_animation_state.dart';

/// Paints the live espresso scene used by [EspressoExtractionAnimation].
///
/// Everything here is presentation only. The fill level comes from the actual
/// shot progress and the first grams decide when the spout stops dripping and
/// becomes a continuous stream. Flow controls the stream thickness and the
/// droplet cadence, so a slow pour visibly drips drop by drop while a fast
/// pour becomes a fuller stream.
class EspressoScenePainter extends CustomPainter {
  EspressoScenePainter({
    required this.state,
    required this.progress,
    required this.flow,
    this.yieldGrams = 0,
    required this.paused,
    required this.t,
    this.dropPhase = 0,
    required this.intensity,
  });

  final EspressoAnimationState state;
  final double progress;
  final double flow;

  /// Real coffee weight in the cup. Presentation only.
  final double yieldGrams;
  final bool paused;
  final double t;

  /// Integrated droplet phase in cycles. Advances faster as flow and weight
  /// increase, without jumping when the rate changes.
  final double dropPhase;
  final double intensity;

  static const _metal = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      Color(0xFF211C17),
      Color(0xFF716351),
      Color(0xFFC5B6A2),
      Color(0xFF857663),
      Color(0xFF2C251F),
    ],
    stops: [0, 0.28, 0.52, 0.76, 1],
  );

  static const _basket = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFFB4A694),
      Color(0xFF716251),
      Color(0xFF3D342B),
      Color(0xFF746553),
    ],
    stops: [0, 0.35, 0.82, 1],
  );

  static const _espresso = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFB06B2E), Color(0xFF713817), Color(0xFF2A1208)],
    stops: [0, 0.48, 1],
  );

  static const _crema = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF3CE93), Color(0xFFD79A57), Color(0xFFB97437)],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;

    final headTop = -h * 0.035;
    final headBottom = h * 0.175;
    final headWidth = w * 0.315;
    final rimY = h * 0.205;
    final basketBottom = h * 0.315;
    final spoutY = basketBottom + h * 0.004;
    final spoutTipY = h * 0.352;
    final cupTop = h * 0.565;
    final cupBottom = h * 0.93;
    final cupHalfTop = w * 0.115;
    final cupHalfBottom = w * 0.086;
    final innerTop = cupTop + h * 0.026;
    final innerBottom = cupBottom - h * 0.018;
    final fill = progress.clamp(0.0, 1.0);
    final surfaceY = innerBottom - (innerBottom - innerTop) * fill;
    final liquidTargetY = math.max(surfaceY, cupTop + h * 0.018);
    final halfAtSurface = cupHalfTop +
        (cupHalfBottom - cupHalfTop) *
            ((surfaceY - cupTop) / (cupBottom - cupTop)).clamp(0.0, 1.0);

    _paintBackdrop(canvas, w, h, cx, surfaceY);
    _paintCounter(canvas, w, h, cx);
    _paintMachine(canvas, w, h, cx, headTop, headBottom, headWidth);
    _paintPortafilter(
      canvas,
      w,
      h,
      cx,
      rimY,
      basketBottom,
      spoutY,
      spoutTipY,
    );
    _paintStreams(
      canvas,
      w,
      h,
      cx,
      spoutTipY,
      liquidTargetY,
    );
    _paintGlass(
      canvas,
      w,
      h,
      cx,
      cupTop,
      cupBottom,
      cupHalfTop,
      cupHalfBottom,
      surfaceY,
      halfAtSurface,
      fill,
    );
    _paintSplash(canvas, w, h, cx, surfaceY, halfAtSurface);
    if (state == EspressoAnimationState.complete) {
      _paintSteam(canvas, w, h, cx, cupTop, cupHalfTop);
    }
  }

  void _paintBackdrop(Canvas canvas, double w, double h, double cx, double surfaceY) {
    final glowCenter = Offset(cx, h * 0.66);
    final glowRect = Rect.fromCircle(center: glowCenter, radius: w * 0.48);
    final glowStrength = 0.045 + intensity * 0.055;
    canvas.drawCircle(
      glowCenter,
      w * 0.48,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.amber.withValues(alpha: glowStrength),
            AppColors.amberDeep.withValues(alpha: glowStrength * 0.35),
            Colors.transparent,
          ],
          stops: const [0, 0.5, 1],
        ).createShader(glowRect),
    );

    // Warm light cone from the group head down towards the cup.
    final cone = Path()
      ..moveTo(cx - w * 0.10, h * 0.18)
      ..lineTo(cx - w * 0.30, h * 0.94)
      ..lineTo(cx + w * 0.30, h * 0.94)
      ..lineTo(cx + w * 0.10, h * 0.18)
      ..close();
    canvas.drawPath(
      cone,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.amberSoft.withValues(alpha: 0.025 + intensity * 0.02),
            AppColors.amber.withValues(alpha: 0.012 + intensity * 0.018),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTRB(0, h * 0.18, w, h * 0.94)),
    );

    // A few slow dust motes make the light feel volumetric.
    for (var i = 0; i < 7; i++) {
      final phase = (t * 0.35 + i * 0.137) % 1.0;
      final x = cx + math.sin(i * 2.31 + t * 2.0) * w * 0.16;
      final y = h * (0.26 + phase * 0.38);
      canvas.drawCircle(
        Offset(x, y),
        0.6 + (i % 3) * 0.35,
        Paint()
          ..color = AppColors.amberSoft.withValues(alpha: 0.05 + intensity * 0.04),
      );
    }

    // Vignette at the top keeps the machine head anchored in shadow.
    canvas.drawRect(
      Rect.fromLTRB(0, 0, w, h * 0.18),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.45),
            Colors.black.withValues(alpha: 0.10),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTRB(0, 0, w, h * 0.18)),
    );
  }

  void _paintCounter(Canvas canvas, double w, double h, double cx) {
    final shadowRect = Rect.fromCenter(
      center: Offset(cx, h * 0.936),
      width: w * 0.48,
      height: h * 0.028,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.42)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.934),
        width: w * 0.34,
        height: h * 0.012,
      ),
      Paint()..color = AppColors.amber.withValues(alpha: 0.045),
    );
    final horizon = Path()
      ..moveTo(0, h * 0.955)
      ..lineTo(w, h * 0.955);
    canvas.drawPath(
      horizon,
      Paint()
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.035),
    );
  }

  void _paintMachine(
    Canvas canvas,
    double w,
    double h,
    double cx,
    double top,
    double bottom,
    double width,
  ) {
    final rect = Rect.fromLTRB(cx - width / 2, top, cx + width / 2, bottom);
    final body = RRect.fromRectAndRadius(
      rect,
      Radius.circular(w * 0.036),
    );
    canvas.drawRRect(
      body,
      Paint()..shader = _metal.createShader(rect),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.16),
    );

    // Recessed dark panel on the face of the group head.
    final panelRect = Rect.fromLTRB(
      cx - width * 0.34,
      top + h * 0.055,
      cx + width * 0.34,
      bottom - h * 0.038,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(panelRect, Radius.circular(w * 0.022)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0D0B08), Color(0xFF1B1712), Color(0xFF0B0907)],
        ).createShader(panelRect),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(panelRect, Radius.circular(w * 0.022)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.08),
    );

    // Tiny status LEDs.
    final ledY = top + h * 0.031;
    final ledPaint = Paint()
      ..color = (state == EspressoAnimationState.extracting ||
              state == EspressoAnimationState.preInfusion)
          ? AppColors.amber
          : const Color(0xFF5A4A37);
    canvas.drawCircle(Offset(cx - w * 0.055, ledY), w * 0.006, ledPaint);
    canvas.drawCircle(
      Offset(cx + w * 0.055, ledY),
      w * 0.006,
      Paint()..color = Colors.white.withValues(alpha: 0.12),
    );

    // Polished collar where the portafilter locks in.
    final collarRect = Rect.fromCenter(
      center: Offset(cx, bottom - h * 0.006),
      width: width * 0.90,
      height: h * 0.032,
    );
    canvas.drawOval(
      collarRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE7DDCD), Color(0xFF9A8A75), Color(0xFF4A4035)],
        ).createShader(collarRect),
    );
    canvas.drawOval(
      collarRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black.withValues(alpha: 0.35),
    );

    // Shower screen underneath.
    final screenRect = Rect.fromCenter(
      center: Offset(cx, bottom + h * 0.003),
      width: width * 0.68,
      height: h * 0.022,
    );
    canvas.drawOval(
      screenRect,
      Paint()..color = const Color(0xFF0C0A07),
    );
    for (var i = 0; i < 7; i++) {
      final dx = (i - 3) * width * 0.075;
      canvas.drawCircle(
        Offset(cx + dx, bottom + h * 0.003),
        w * 0.0022,
        Paint()..color = Colors.white.withValues(alpha: 0.10),
      );
    }

    // Soft reflection down the left edge.
    final highlight = Path()
      ..moveTo(cx - width * 0.42, top + h * 0.02)
      ..lineTo(cx - width * 0.36, bottom - h * 0.02);
    canvas.drawPath(
      highlight,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.16),
    );
  }

  void _paintPortafilter(
    Canvas canvas,
    double w,
    double h,
    double cx,
    double rimY,
    double basketBottom,
    double spoutY,
    double spoutTipY,
  ) {
    // Wooden handle first, tucked behind the basket.
    final handleStart = Offset(cx + w * 0.125, rimY + h * 0.012);
    final handleEnd = Offset(w * 0.955, rimY - h * 0.002);
    canvas.drawLine(
      handleStart,
      handleEnd,
      Paint()
        ..color = const Color(0xFF2B1A10)
        ..strokeWidth = w * 0.040
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      handleStart + const Offset(0, -2),
      handleEnd + const Offset(-1, -3),
      Paint()
        ..color = const Color(0xFF845531)
        ..strokeWidth = w * 0.014
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      handleStart + const Offset(0, -4),
      handleEnd + const Offset(-1, -5),
      Paint()
        ..color = const Color(0x66D9A46A)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
    final collar = RRect.fromRectAndRadius(
      Rect.fromCenter(center: handleStart, width: w * 0.028, height: h * 0.040),
      Radius.circular(w * 0.009),
    );
    canvas.drawRRect(collar, Paint()..color = const Color(0xFF6B5D4C));
    canvas.drawRRect(
      collar,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.20),
    );

    // Basket.
    final rimHalf = w * 0.145;
    final bottomHalf = w * 0.118;
    final basketRect = Rect.fromLTRB(
      cx - rimHalf,
      rimY,
      cx + rimHalf,
      basketBottom,
    );
    final basket = Path()
      ..moveTo(cx - rimHalf, rimY)
      ..lineTo(cx - bottomHalf, basketBottom - h * 0.012)
      ..quadraticBezierTo(
        cx - bottomHalf,
        basketBottom,
        cx - bottomHalf + w * 0.020,
        basketBottom,
      )
      ..lineTo(cx + bottomHalf - w * 0.020, basketBottom)
      ..quadraticBezierTo(
        cx + bottomHalf,
        basketBottom,
        cx + bottomHalf,
        basketBottom - h * 0.012,
      )
      ..lineTo(cx + rimHalf, rimY)
      ..close();
    canvas.drawPath(
      basket,
      Paint()..shader = _basket.createShader(basketRect),
    );
    canvas.drawPath(
      basket,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.16),
    );

    // Vertical brushed-metal ridges.
    for (var i = -2; i <= 2; i++) {
      final xTop = cx + i * rimHalf * 0.32;
      final xBottom = cx + i * bottomHalf * 0.32;
      canvas.drawLine(
        Offset(xTop, rimY + h * 0.012),
        Offset(xBottom, basketBottom - h * 0.010),
        Paint()
          ..strokeWidth = 0.7
          ..color = Colors.white.withValues(alpha: i == 0 ? 0.09 : 0.045),
      );
    }

    // Basket rim.
    final rimRect = Rect.fromCenter(
      center: Offset(cx, rimY),
      width: rimHalf * 2,
      height: h * 0.034,
    );
    canvas.drawOval(
      rimRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE9DECE), Color(0xFF9B8B75), Color(0xFF4D4237)],
        ).createShader(rimRect),
    );
    canvas.drawOval(
      rimRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.22),
    );
    final openingRect = Rect.fromCenter(
      center: Offset(cx, rimY),
      width: rimHalf * 2 - w * 0.016,
      height: h * 0.024,
    );
    canvas.drawOval(
      openingRect,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF3A2415), Color(0xFF150D08)],
        ).createShader(openingRect),
    );

    // Twin spouts.
    for (final dir in [-1.0, 1.0]) {
      final sx = cx + dir * w * 0.052;
      final spoutRect = Rect.fromLTRB(
        sx - w * 0.020,
        spoutY,
        sx + w * 0.020,
        spoutTipY,
      );
      final spout = Path()
        ..moveTo(sx - w * 0.020, spoutY)
        ..lineTo(sx + w * 0.020, spoutY)
        ..lineTo(sx + w * 0.011, spoutTipY)
        ..quadraticBezierTo(
          sx,
          spoutTipY + h * 0.010,
          sx - w * 0.011,
          spoutTipY,
        )
        ..close();
      canvas.drawPath(
        spout,
        Paint()..shader = _basket.createShader(spoutRect),
      );
      canvas.drawPath(
        spout,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.black.withValues(alpha: 0.35),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(sx, spoutTipY),
          width: w * 0.018,
          height: h * 0.008,
        ),
        Paint()..color = const Color(0xFF1D120A),
      );
    }
  }

  void _paintStreams(
    Canvas canvas,
    double w,
    double h,
    double cx,
    double spoutTipY,
    double targetY,
  ) {
    if (intensity <= 0.004 ||
        state == EspressoAnimationState.idle ||
        paused) {
      return;
    }

    final flowNorm = (flow / 2.4).clamp(0.0, 1.4);
    final preInfusion = state == EspressoAnimationState.preInfusion;
    final weight = math.max(0.0, yieldGrams);

    // The first grams leave the spout as separate drips. A continuous stream
    // only fades in once the cup has some weight and the scale reports real
    // flow, so the animation follows the pour instead of a fixed timer.
    final streamMix = preInfusion
        ? 0.0
        : ((weight - 2.5) / 3.5).clamp(0.0, 1.0) *
            ((flow - 0.7) / 1.1).clamp(0.0, 1.0);
    final streamAlpha = intensity * streamMix;
    final travel = math.max(1.0, targetY - spoutTipY - h * 0.012);

    for (final dir in [-1.0, 1.0]) {
      final x = cx + dir * w * 0.052;
      final sway = math.sin(t * math.pi * 2 * 0.8 + dir) * w * 0.0035;

      // Continuous liquid stream only after the first drops have landed.
      if (streamAlpha > 0.01) {
        final path = Path()
          ..moveTo(x, spoutTipY + h * 0.006)
          ..cubicTo(
            x + sway,
            spoutTipY + travel * 0.34,
            x - sway,
            spoutTipY + travel * 0.70,
            x + sway * 0.35,
            targetY,
          );
        final streamRect = Rect.fromLTRB(
          x - w * 0.02,
          spoutTipY,
          x + w * 0.02,
          targetY,
        );

        // Ambient glow around the stream.
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.024
            ..strokeCap = StrokeCap.round
            ..color = AppColors.amber.withValues(alpha: 0.055 * streamAlpha)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );

        // Liquid core.
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth =
                (w * 0.0045 + flowNorm * w * 0.0045) * streamAlpha
            ..strokeCap = StrokeCap.round
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFFF4CF95).withValues(alpha: 0.92 * streamAlpha),
                const Color(0xFFD08A46).withValues(alpha: 0.88 * streamAlpha),
                const Color(0xFF8A481D).withValues(alpha: 0.80 * streamAlpha),
              ],
            ).createShader(streamRect),
        );

        // A narrow specular line makes the stream read as liquid.
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withValues(alpha: 0.24 * streamAlpha),
        );
      }

      // A bead of coffee swells at the spout. It pulses in step with the
      // droplet cadence so the drip reads as one continuous action.
      final beadPulse =
          0.75 + 0.25 * math.sin(dropPhase * math.pi * 2 + dir);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, spoutTipY + h * 0.005),
          width: w * (preInfusion ? 0.010 : 0.007) * beadPulse,
          height: h * (preInfusion ? 0.008 : 0.0065) * beadPulse,
        ),
        Paint()
          ..color =
              const Color(0xFFD6934C).withValues(alpha: 0.55 * intensity),
      );

      // Droplets. They accelerate under gravity and fade at both ends. Early
      // on there is a single slow drop per side; once the stream is running
      // the cadence and count follow the measured flow.
      final drops = streamMix > 0.65 ? 2 : 1;
      final sideOffset = dir > 0 ? 0.5 : 0.0;
      final dropScale = 1.10 - 0.25 * streamMix;
      for (var d = 0; d < drops; d++) {
        final phase =
            (dropPhase + sideOffset + d / drops) % 1.0;
        final eased = phase * phase;
        final y = spoutTipY + h * 0.014 + travel * eased;
        final alpha = math.sin(phase * math.pi) * intensity;
        final dx = math.sin(phase * 5.0 + d + dir) * w * 0.0025;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x + dx, y),
            width: w * (preInfusion ? 0.010 : 0.0065) * dropScale,
            height: h * (preInfusion ? 0.020 : 0.013) * dropScale,
          ),
          Paint()
            ..color = const Color(0xFFE0A25D).withValues(alpha: 0.88 * alpha),
        );
        canvas.drawCircle(
          Offset(x + dx - w * 0.0015, y - h * 0.003),
          w * 0.0016,
          Paint()..color = Colors.white.withValues(alpha: 0.55 * alpha),
        );
      }
    }
  }

  void _paintGlass(
    Canvas canvas,
    double w,
    double h,
    double cx,
    double cupTop,
    double cupBottom,
    double cupHalfTop,
    double cupHalfBottom,
    double surfaceY,
    double halfAtSurface,
    double fill,
  ) {
    final glass = Path()
      ..moveTo(cx - cupHalfTop, cupTop)
      ..lineTo(cx - cupHalfBottom, cupBottom - h * 0.020)
      ..quadraticBezierTo(
        cx - cupHalfBottom,
        cupBottom,
        cx - cupHalfBottom + w * 0.020,
        cupBottom,
      )
      ..lineTo(cx + cupHalfBottom - w * 0.020, cupBottom)
      ..quadraticBezierTo(
        cx + cupHalfBottom,
        cupBottom,
        cx + cupHalfBottom,
        cupBottom - h * 0.020,
      )
      ..lineTo(cx + cupHalfTop, cupTop)
      ..close();

    final glassRect = Rect.fromLTRB(
      cx - cupHalfTop,
      cupTop,
      cx + cupHalfTop,
      cupBottom,
    );

    // Saucer shadow under the glass.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, cupBottom + h * 0.004),
        width: cupHalfTop * 2.9,
        height: h * 0.018,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.34),
    );

    // Glass body.
    canvas.drawPath(
      glass,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.075),
            Colors.white.withValues(alpha: 0.018),
            Colors.white.withValues(alpha: 0.050),
          ],
          stops: const [0, 0.62, 1],
        ).createShader(glassRect),
    );

    if (fill > 0.004) {
      canvas.save();
      canvas.clipPath(glass);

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

      // Crema thickens as the shot develops.
      final cremaHeight =
          h * (0.008 + 0.020 * progress.clamp(0.0, 1.0));
      final cremaRect = Rect.fromLTRB(
        cx - cupHalfTop,
        surfaceY,
        cx + cupHalfTop,
        surfaceY + cremaHeight,
      );
      canvas.drawRect(
        cremaRect,
        Paint()..shader = _crema.createShader(cremaRect),
      );

      // Wavy crema surface.
      final surface = Path();
      final rx = halfAtSurface - w * 0.004;
      final ry = h * 0.008;
      for (var i = 0; i <= 32; i++) {
        final angle = (i / 32) * math.pi * 2;
        final ripple = math.sin(angle * 3 + t * math.pi * 2) *
            (0.5 + intensity * 1.1);
        final x = cx + math.cos(angle) * rx;
        final y = surfaceY + math.sin(angle) * ry + ripple;
        if (i == 0) {
          surface.moveTo(x, y);
        } else {
          surface.lineTo(x, y);
        }
      }
      surface.close();
      canvas.drawPath(
        surface,
        Paint()
          ..shader = _crema.createShader(
            Rect.fromCenter(
              center: Offset(cx, surfaceY),
              width: rx * 2,
              height: math.max(2, ry * 2),
            ),
          ),
      );

      // Crema swirls and micro-foam.
      final swirlRect = Rect.fromCenter(
        center: Offset(cx, surfaceY),
        width: rx * 1.6,
        height: ry * 1.4,
      );
      canvas.drawArc(
        swirlRect,
        math.pi * 0.15,
        math.pi * 0.72,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFF7DCA7).withValues(alpha: 0.30),
      );
      canvas.drawArc(
        swirlRect,
        math.pi * 1.05,
        math.pi * 0.55,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF8D4E22).withValues(alpha: 0.28),
      );
      for (var i = 0; i < 5; i++) {
        final angle = i * 2.399;
        final radius = (0.25 + (i % 3) * 0.22) * rx;
        canvas.drawCircle(
          Offset(
            cx + math.cos(angle) * radius,
            surfaceY + math.sin(angle) * ry * 0.6,
          ),
          0.7 + (i % 2) * 0.5,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.18 + intensity * 0.06),
        );
      }

      // Expanding ripples at the impact point.
      if (intensity > 0.05) {
        for (var i = 0; i < 2; i++) {
          final p = (t + i * 0.5) % 1.0;
          final rect = Rect.fromCenter(
            center: Offset(cx, surfaceY),
            width: (rx * 0.20 + p * rx * 0.55) * 2,
            height: ry * (0.6 + p * 0.8),
          );
          canvas.drawOval(
            rect,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = Colors.white.withValues(alpha: 0.16 * (1 - p) * intensity),
          );
        }
      }

      canvas.restore();
    }

    // Glass rim.
    final rimRect = Rect.fromCenter(
      center: Offset(cx, cupTop),
      width: cupHalfTop * 2,
      height: h * 0.022,
    );
    canvas.drawOval(
      rimRect,
      Paint()..color = Colors.white.withValues(alpha: 0.035),
    );
    canvas.drawOval(
      rimRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.26),
    );
    canvas.drawPath(
      glass,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = Colors.white.withValues(alpha: 0.18),
    );

    // Glass highlight on the left wall.
    canvas.save();
    canvas.clipPath(glass);
    final leftGloss = Rect.fromLTRB(
      cx - cupHalfTop + w * 0.012,
      cupTop + h * 0.020,
      cx - cupHalfTop + w * 0.048,
      cupBottom - h * 0.030,
    );
    canvas.drawRect(
      leftGloss,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.10),
            Colors.white.withValues(alpha: 0.015),
          ],
        ).createShader(leftGloss),
    );
    final rightGloss = Rect.fromLTRB(
      cx + cupHalfTop - w * 0.024,
      cupTop + h * 0.060,
      cx + cupHalfTop - w * 0.014,
      cupBottom - h * 0.080,
    );
    canvas.drawRect(
      rightGloss,
      Paint()..color = Colors.white.withValues(alpha: 0.055),
    );
    canvas.restore();

    // Thick base line.
    canvas.drawLine(
      Offset(cx - cupHalfBottom + w * 0.010, cupBottom - h * 0.008),
      Offset(cx + cupHalfBottom - w * 0.010, cupBottom - h * 0.008),
      Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.10),
    );
  }

  void _paintSplash(
    Canvas canvas,
    double w,
    double h,
    double cx,
    double surfaceY,
    double halfAtSurface,
  ) {
    if (intensity <= 0.05 || paused || yieldGrams < 1.5) return;

    final impact =
        intensity * (0.35 + 0.65 * (flow / 2.4).clamp(0.0, 1.0));

    // Amber micro-particles around the impact point.
    for (var i = 0; i < 10; i++) {
      final phase = (t * 1.7 + i * 0.173) % 1.0;
      final side = i.isEven ? -1.0 : 1.0;
      final x = cx +
          side * (w * 0.008 + phase * halfAtSurface * 0.85) +
          math.sin(i * 2.0) * w * 0.006;
      final y = surfaceY -
          math.sin(phase * math.pi) * h * 0.020 +
          phase * h * 0.008;
      final alpha = (1 - phase) * impact * 0.55;
      canvas.drawCircle(
        Offset(x, y),
        0.7 + (i % 3) * 0.35,
        Paint()..color = const Color(0xFFF0BE7C).withValues(alpha: alpha),
      );
    }
  }

  void _paintSteam(
    Canvas canvas,
    double w,
    double h,
    double cx,
    double cupTop,
    double cupHalfTop,
  ) {
    final steamPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5)
      ..color = Colors.white.withValues(alpha: 0.075);

    for (var i = 0; i < 3; i++) {
      final side = i - 1;
      final baseX = cx + side * cupHalfTop * 0.55;
      final baseY = cupTop - h * 0.005;
      final path = Path()..moveTo(baseX, baseY);
      path.cubicTo(
        baseX - w * 0.018,
        baseY - h * 0.035,
        baseX + w * 0.020,
        baseY - h * 0.070,
        baseX - w * 0.010,
        baseY - h * 0.115,
      );
      canvas.drawPath(path, steamPaint);
    }
  }

  @override
  bool shouldRepaint(covariant EspressoScenePainter old) =>
      old.state != state ||
      old.progress != progress ||
      old.flow != flow ||
      old.yieldGrams != yieldGrams ||
      old.paused != paused ||
      old.t != t ||
      old.dropPhase != dropPhase ||
      old.intensity != intensity;
}
