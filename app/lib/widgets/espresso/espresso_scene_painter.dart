import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'espresso_animation_state.dart';

/// Photorealistic coffee extraction overlay painted strictly on top of the
/// 3:2 Concept 2 studio base photograph (`assets/images/espresso_studio_base.jpg`).
///
/// Every coordinate, radius, thickness, blur, and height is strictly
/// proportional to the actual 3:2 rendered image size (`w` x `h`) — with NO
/// fixed pixel clamps — so droplets, converging ribbons, blonding, liquid
/// level, and crema align pixel-perfectly with the real basket underside and
/// double-walled borosilicate glass at ANY card size (compact live or full idle).
///
/// Presentation only: all fill, stream thickness, and stage timing are driven
/// by the real [state], [progress], [flow], and [yieldGrams] supplied by the
/// brew controller.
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
  final double yieldGrams;
  final bool paused;
  final double t;
  final double dropPhase;
  final double intensity;

  // Exact normalized geometry measured on the 1248x832 Concept 2 base photo.
  static const _basketCx = 0.494;
  static const _basketCy = 0.316;
  static const _basketRx = 0.095;
  static const _basketRy = 0.036;
  static const _streamTopY = 0.340;

  static const _glassCx = 0.499;
  static const _glassTopY = 0.548;
  static const _glassBottomY = 0.802;
  static const _glassTopHw = 0.0845;
  static const _glassMidHw = 0.0795;

  @override
  void paint(Canvas canvas, Size size) {
    if (state == EspressoAnimationState.idle &&
        yieldGrams <= 0.01 &&
        progress <= 0.001) {
      return;
    }

    final w = size.width;
    final h = size.height;
    // Exact proportional scale against the 1248x832 source photograph.
    // Never clamp: clamping distorts stream/cone geometry on compact cards.
    final u = w / 1248.0;

    final p = progress.clamp(0.0, 1.0);
    final isPre = state == EspressoAnimationState.preInfusion;
    final isExtracting = state == EspressoAnimationState.extracting;
    final isComplete = state == EspressoAnimationState.complete;
    final activeStream = isExtracting && !paused;

    // 1. Subtle wet sheen & espresso beads under the stainless basket.
    if (isPre || isExtracting || (isComplete && intensity > 0.02)) {
      _drawBasketActivity(
        canvas,
        w,
        h,
        u,
        isPre: isPre,
        isExtracting: isExtracting,
        p: p,
      );
    }

    // 2. Determine liquid surface Y inside the double-walled glass.
    final hasLiquid =
        isExtracting || isComplete || yieldGrams > 0.05 || p > 0.003;
    final visualFill = hasLiquid
        ? math
            .max(p * 0.78, (yieldGrams / 45.0).clamp(0.0, 0.78))
            .clamp(0.0, 0.80)
        : 0.0;
    final cavityHeight = (_glassBottomY - _glassTopY) * h;
    final surfaceY = hasLiquid
        ? (_glassBottomY * h) - cavityHeight * (0.04 + visualFill * 0.96)
        : (_glassBottomY - 0.012) * h;

    // 3. Soft backlit steam wisps rising gently above the glass.
    if ((isExtracting || isComplete) && !paused && visualFill > 0.08) {
      _drawSteam(canvas, w, h, u, surfaceY, opacity: isComplete ? 0.22 : 0.34);
    }

    // 4. First droplets during pre-infusion & very early pour, or final drip.
    final earlyBlend = _smoothstep(0.0, 3.0, yieldGrams);
    if (isPre && !paused) {
      _drawDroplets(
        canvas,
        w,
        h,
        u,
        targetY: _glassBottomY * h - 2 * u,
        count: 3,
        strength: 0.95,
      );
    } else if (activeStream && earlyBlend < 0.85) {
      _drawDroplets(
        canvas,
        w,
        h,
        u,
        targetY: surfaceY,
        count: 2,
        strength: (1.0 - earlyBlend) * 0.9,
      );
    } else if (isComplete && intensity > 0.05 && !paused) {
      _drawHangingDrop(canvas, w, h, u, opacity: intensity * 0.85);
    }

    // 5. Converging multi-streams -> single glossy amber center stream with blonding.
    if (activeStream || (isComplete && intensity > 0.03)) {
      final streamAlpha = (isComplete ? intensity : math.max(intensity, earlyBlend))
          .clamp(0.0, 1.0);
      if (streamAlpha > 0.02) {
        _drawStreamsAndCone(
          canvas,
          w,
          h,
          u,
          surfaceY: surfaceY,
          progress: p,
          alpha: streamAlpha,
          multiStreamFactor: (1.0 - _smoothstep(0.08, 0.32, p)).clamp(0.0, 1.0),
        );
      }
    }

    // 6. Rising espresso body, tiger-striped crema, ripples & glass rim reflection.
    if (hasLiquid && visualFill > 0.004) {
      _drawGlassLiquidAndCrema(
        canvas,
        w,
        h,
        u,
        visualFill: visualFill,
        surfaceY: surfaceY,
        progress: p,
        pouring: activeStream && intensity > 0.15,
      );
    }
  }

  /// Darkens the steel perforations with wet espresso and paints shimmering beads.
  void _drawBasketActivity(
    Canvas canvas,
    double w,
    double h,
    double u, {
    required bool isPre,
    required bool isExtracting,
    required double p,
  }) {
    final rect = Rect.fromCenter(
      center: Offset(_basketCx * w, _basketCy * h),
      width: _basketRx * 2 * w,
      height: _basketRy * 2 * h,
    );

    final wetStrength = isPre
        ? (0.48 + 0.32 * _pulse(0.6))
        : isExtracting
            ? 0.90
            : 0.38 * intensity;

    canvas.save();
    canvas.clipPath(Path()..addOval(rect));

    // Rich dark espresso saturation pooling across the basket holes.
    final poolPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, 0.15),
        radius: 0.94,
        colors: [
          _blondingColor(p).withValues(alpha: 0.80 * wetStrength),
          const Color(0xFF2B1306).withValues(alpha: 0.84 * wetStrength),
          const Color(0xFF140903).withValues(alpha: 0.56 * wetStrength),
        ],
        stops: const [0.0, 0.56, 1.0],
      ).createShader(rect);
    canvas.drawOval(rect, poolPaint);

    // Individual glossy amber beads coalescing across the underside.
    const beadOffsets = <Offset>[
      Offset(-0.62, -0.10),
      Offset(-0.38, 0.25),
      Offset(-0.20, -0.22),
      Offset(0.0, 0.12),
      Offset(0.22, -0.18),
      Offset(0.40, 0.22),
      Offset(0.60, -0.05),
      Offset(-0.12, 0.42),
      Offset(0.16, 0.40),
    ];

    final beadAlpha = isPre
        ? 0.92
        : isExtracting
            ? (1.0 - _smoothstep(0.18, 0.48, p)) * 0.88
            : 0.30 * intensity;

    if (beadAlpha > 0.04) {
      for (var i = 0; i < beadOffsets.length; i++) {
        final o = beadOffsets[i];
        final wobble =
            paused ? 0.5 : (0.5 + 0.5 * math.sin(t * 2.2 + i * 1.17));
        final bx = _basketCx * w + o.dx * _basketRx * w;
        final by = _basketCy * h + o.dy * _basketRy * h;
        final br = (3.4 + 2.6 * wobble) * u;

        final color = Color.lerp(
          const Color(0xFF6B3110),
          _blondingColor(p),
          0.35 + 0.4 * wobble,
        )!;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(bx, by),
            width: br * 2.1,
            height: br * 1.75,
          ),
          Paint()..color = color.withValues(alpha: beadAlpha),
        );
        canvas.drawCircle(
          Offset(bx - br * 0.32, by - br * 0.32),
          br * 0.34,
          Paint()
            ..color = const Color(0xFFFFE6BE).withValues(alpha: beadAlpha * 0.72),
        );
      }
    }
    canvas.restore();
  }

  /// Renders slow amber droplets falling from the basket bottom into the glass.
  void _drawDroplets(
    Canvas canvas,
    double w,
    double h,
    double u, {
    required double targetY,
    required int count,
    required double strength,
  }) {
    final startY = (_basketCy + _basketRy * 0.65) * h;
    final travel = math.max(4.0, targetY - startY);

    for (var i = 0; i < count; i++) {
      final frac = (dropPhase + i / count) % 1.0;
      final cx = (_basketCx + (i - (count - 1) * 0.5) * 0.015) * w;

      if (frac < 0.28) {
        final grow = frac / 0.28;
        final r = (3.6 + 5.2 * grow) * u;
        _paintDrop(canvas, Offset(cx, startY + r * 0.65 * grow), r, strength);
      } else {
        final fall = (frac - 0.28) / 0.72;
        final y = startY + travel * fall * fall;
        final r = (5.0 + 1.4 * (1 - fall)) * u;
        final stretch = 1.15 + fall * 0.90;
        _paintDrop(
          canvas,
          Offset(cx, y),
          r,
          strength * (1.0 - _smoothstep(0.92, 1.0, fall)),
          stretchY: stretch,
        );
      }
    }
  }

  void _drawHangingDrop(
    Canvas canvas,
    double w,
    double h,
    double u, {
    required double opacity,
  }) {
    _paintDrop(
      canvas,
      Offset(_basketCx * w, (_basketCy + _basketRy * 0.72) * h + 4.0 * u),
      5.2 * u,
      opacity,
    );
  }

  void _paintDrop(
    Canvas canvas,
    Offset center,
    double r,
    double alpha, {
    double stretchY = 1.25,
  }) {
    if (alpha <= 0.02) return;
    final rect = Rect.fromCenter(
      center: center,
      width: r * 1.55,
      height: r * 2.0 * stretchY,
    );
    final dropPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF3E1907), Color(0xFFA85B1E), Color(0xFFE5A44D)],
      ).createShader(rect);
    canvas.drawOval(rect, dropPaint..color = dropPaint.color.withValues(alpha: alpha));
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx - r * 0.24, center.dy - r * 0.2),
        width: r * 0.36,
        height: r * 0.75,
      ),
      Paint()..color = const Color(0xFFFFEAC4).withValues(alpha: alpha * 0.65),
    );
  }

  /// Paints the iconic bottomless extraction cone (multiple ribbons merging into
  /// a single glossy amber stream) and shifts color lighter during blonding.
  void _drawStreamsAndCone(
    Canvas canvas,
    double w,
    double h,
    double u, {
    required double surfaceY,
    required double progress,
    required double alpha,
    required double multiStreamFactor,
  }) {
    final cx = _glassCx * w;
    final topY = _streamTopY * h;
    final botY = math.max(topY + 4.0 * u, surfaceY + 4.0 * u);

    // Proportions matched strictly to the 1248x832 Concept 2 photo.
    final flowNorm = (flow / 2.2).clamp(0.32, 1.35);
    final streamHalfW = (7.2 + 6.4 * flowNorm) * u;
    final coneHalfW = (46.0 + 26.0 * multiStreamFactor) * u;
    final coneHeight = (34.0 + 18.0 * multiStreamFactor) * u;
    final sway = paused ? 0.0 : math.sin(t * 5.2) * 1.6 * u;

    final streamColor = _blondingColor(progress);
    final darkEdge = Color.lerp(const Color(0xFF280F05), streamColor, 0.32)!;
    final highlight = Color.lerp(streamColor, const Color(0xFFFFE5B4), 0.58)!;

    // 1. Secondary converging side ribbons (visible early, merge cleanly into center).
    if (multiStreamFactor > 0.05) {
      final ribAlpha = alpha * multiStreamFactor;
      for (final side in const [-1.0, -0.58, 0.58, 1.0]) {
        final sx = _basketCx * w + side * _basketRx * 0.62 * w;
        final sy = (_basketCy + _basketRy * 0.35) * h;
        final ribbon = Path()
          ..moveTo(sx - 3.8 * u, sy)
          ..quadraticBezierTo(
            sx + (cx - sx) * 0.44,
            topY + coneHeight * 0.55,
            cx - streamHalfW * 0.35 + sway * 0.4,
            topY + coneHeight * 1.15,
          )
          ..lineTo(
            cx + streamHalfW * 0.35 + sway * 0.4,
            topY + coneHeight * 1.15,
          )
          ..quadraticBezierTo(
            sx + (cx - sx) * 0.44,
            topY + coneHeight * 0.45,
            sx + 3.8 * u,
            sy,
          )
          ..close();
        canvas.drawPath(
          ribbon,
          Paint()
            ..color = Color.lerp(darkEdge, streamColor, 0.55)!
                .withValues(alpha: ribAlpha * 0.88),
        );
      }
    }

    // 2. Main velvety converging cone + glossy center stream.
    final streamPath = Path()
      ..moveTo(cx - coneHalfW, (_basketCy + _basketRy * 0.22) * h)
      ..cubicTo(
        cx - coneHalfW * 0.62,
        topY + coneHeight * 0.48,
        cx - streamHalfW * 1.25,
        topY + coneHeight * 0.90,
        cx - streamHalfW + sway * 0.35,
        topY + coneHeight * 1.22,
      )
      ..lineTo(cx - streamHalfW * 0.84 + sway, botY)
      ..lineTo(cx + streamHalfW * 0.84 + sway, botY)
      ..lineTo(cx + streamHalfW + sway * 0.35, topY + coneHeight * 1.22)
      ..cubicTo(
        cx + streamHalfW * 1.25,
        topY + coneHeight * 0.90,
        cx + coneHalfW * 0.62,
        topY + coneHeight * 0.48,
        cx + coneHalfW,
        (_basketCy + _basketRy * 0.22) * h,
      )
      ..close();

    final streamBounds =
        Rect.fromLTRB(cx - coneHalfW, _basketCy * h, cx + coneHalfW, botY);
    canvas.drawPath(
      streamPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            darkEdge.withValues(alpha: alpha),
            streamColor.withValues(alpha: alpha),
            highlight.withValues(alpha: alpha * 0.95),
            streamColor.withValues(alpha: alpha),
            darkEdge.withValues(alpha: alpha),
          ],
          stops: const [0.0, 0.24, 0.48, 0.72, 1.0],
        ).createShader(streamBounds),
    );

    // 3. Animated tiger-stripe & golden backlight shimmer traveling down the stream.
    canvas.save();
    canvas.clipPath(streamPath);
    final phase = paused ? 0.0 : (t * 2.8) % 1.0;
    for (var i = 0; i < 4; i++) {
      final sy = topY + ((phase + i * 0.25) % 1.0) * (botY - topY);
      final stripeH = (26.0 + 14.0 * (i % 2)) * u;
      final isLight = i.isEven;
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(cx + (isLight ? -1.8 : 2.0) * u + sway * 0.5, sy),
          width: streamHalfW * 0.78,
          height: stripeH,
        ),
        Paint()
          ..color = (isLight ? const Color(0xFFFFE1AB) : const Color(0xFF311306))
              .withValues(alpha: alpha * (isLight ? 0.36 : 0.28))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5.0 * u),
      );
    }
    canvas.restore();
  }

  /// Clips and paints the rising espresso body, swirling crema, impact ripples,
  /// and crisp glass rim highlights INSIDE the real double-walled borosilicate glass.
  void _drawGlassLiquidAndCrema(
    Canvas canvas,
    double w,
    double h,
    double u, {
    required double visualFill,
    required double surfaceY,
    required double progress,
    required bool pouring,
  }) {
    final cavity = _buildGlassCavityPath(w, h);
    final topY = _glassTopY * h;
    final botY = _glassBottomY * h;
    final liquidHeight = math.max(0.0, botY - surfaceY);
    final cx = _glassCx * w;
    final surfaceHw = _glassHalfWidthAtY(surfaceY, w, h);

    // Crema thickens naturally as the shot progresses.
    final cremaThickness =
        (14.0 + 32.0 * math.min(1.0, visualFill * 1.45)) * u;
    final bodyRect = Rect.fromLTRB(
      cx - _glassTopHw * w,
      surfaceY,
      cx + _glassTopHw * w,
      botY + 4 * u,
    );

    canvas.save();
    canvas.clipPath(cavity);

    // 1. Backlit espresso liquid body (deep dark bottom -> glowing warm amber near top).
    final bodyColorMid = Color.lerp(
      const Color(0xFF5A2A0E),
      const Color(0xFF9C541F),
      _smoothstep(0.2, 0.9, progress),
    )!;
    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          bodyColorMid,
          const Color(0xFF471F0A),
          const Color(0xFF1E0B04),
        ],
        stops: const [0.0, 0.56, 1.0],
      ).createShader(bodyRect);
    canvas.drawRect(bodyRect, bodyPaint);

    // 2. Subtle luminous golden backlit core glow inside the liquid.
    final glowCenter = Offset(cx, surfaceY + liquidHeight * 0.38);
    canvas.drawOval(
      Rect.fromCenter(
        center: glowCenter,
        width: surfaceHw * 1.55,
        height: math.max(8 * u, liquidHeight * 0.78),
      ),
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFD68837).withValues(alpha: 0.42),
            const Color(0xFF8C4516).withValues(alpha: 0.14),
            Colors.transparent,
          ],
        ).createShader(bodyRect),
    );

    // 3. Swirling crema cloud beneath the surface during pouring.
    if (liquidHeight > 18 * u) {
      final swirlShift = paused ? 0.0 : math.sin(t * 2.1) * 10.0 * u;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + swirlShift, surfaceY + cremaThickness * 1.08),
          width: surfaceHw * 1.48,
          height: cremaThickness * 1.45,
        ),
        Paint()
          ..color = const Color(0xFFC98038).withValues(alpha: 0.38)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12.0 * u),
      );
    }

    // 4. Velvety top crema band with mottled tiger-striping.
    final cremaBandRect = Rect.fromLTRB(
      cx - surfaceHw - 6 * u,
      surfaceY - 2 * u,
      cx + surfaceHw + 6 * u,
      surfaceY + cremaThickness,
    );
    canvas.drawRect(
      cremaBandRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Color(0xFFF3C681),
            Color(0xFFD7964E),
            Color(0xFFAA672A),
            Color(0xFF5D2C10),
          ],
          stops: const [0.0, 0.35, 0.76, 1.0],
        ).createShader(cremaBandRect),
    );

    // Bright meniscus ring where the crema meets the backlit glass surface.
    final meniscusRect = Rect.fromCenter(
      center: Offset(cx, surfaceY + 1.5 * u),
      width: surfaceHw * 1.98,
      height: (16.0 + 4.0 * (pouring ? 1 : 0)) * u,
    );
    canvas.drawOval(
      meniscusRect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.2),
          radius: 0.95,
          colors: const [
            Color(0xFFFFDEAA),
            Color(0xFFDD9A4E),
            Color(0xFF9C5B23),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(meniscusRect),
    );

    // Impact ripple rings right beneath the falling stream.
    if (pouring) {
      final ripple = paused ? 0.3 : (t * 2.4) % 1.0;
      for (var i = 0; i < 2; i++) {
        final rf = (ripple + i * 0.5) % 1.0;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx, surfaceY + 1.2 * u),
            width: 18.0 * u + rf * surfaceHw * 1.25,
            height: (4.5 + rf * 8.5) * u,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0 * u
            ..color =
                const Color(0xFFFFE7BE).withValues(alpha: (1.0 - rf) * 0.62),
        );
      }
    }

    // Fine rising crema micro-bubbles inside the liquid wall.
    final bubbleCount = (visualFill * 18).round();
    for (var i = 0; i < bubbleCount; i++) {
      final seed = (i * 1.6180339) % 1.0;
      final rise = paused ? (i * 0.13) % 1.0 : ((t * 0.45 + seed * 3.1) % 1.0);
      final bx = cx + (seed * 2.0 - 1.0) * surfaceHw * 0.85;
      final by = surfaceY +
          4.0 * u +
          (1.0 - rise) * math.min(cremaThickness * 1.6, liquidHeight * 0.7);
      final br = (1.1 + (i % 3) * 0.65) * u;
      canvas.drawCircle(
        Offset(bx, by),
        br,
        Paint()..color = const Color(0xFFFFEAC6).withValues(alpha: 0.42),
      );
    }

    // 5. Translucent studio glass reflection streaks OVER the coffee.
    final leftRefl = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.24),
          Colors.white.withValues(alpha: 0.08),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTRB(cx - _glassTopHw * w, topY, cx, botY));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          cx - _glassMidHw * 0.84 * w,
          surfaceY,
          cx - _glassMidHw * 0.69 * w,
          botY - 16 * u,
        ),
        Radius.circular(8 * u),
      ),
      leftRefl,
    );

    final rightRefl = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.18),
          Colors.white.withValues(alpha: 0.05),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTRB(cx, topY, cx + _glassTopHw * w, botY));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          cx + _glassMidHw * 0.74 * w,
          surfaceY,
          cx + _glassMidHw * 0.84 * w,
          botY - 22 * u,
        ),
        Radius.circular(7 * u),
      ),
      rightRefl,
    );

    canvas.restore();
  }

  /// Delicate warm backlit steam wisps rising from the glass during active brew & finish.
  void _drawSteam(
    Canvas canvas,
    double w,
    double h,
    double u,
    double surfaceY, {
    required double opacity,
  }) {
    final cx = _glassCx * w;
    final topTarget = (_basketCy + _basketRy * 1.4) * h;
    final span = math.max(12 * u, surfaceY - topTarget);

    for (var i = 0; i < 3; i++) {
      final ph = paused ? i * 0.33 : (t * 0.35 + i * 0.33) % 1.0;
      final baseX = cx + (i - 1) * 26.0 * u;
      final y0 = surfaceY - ph * span * 0.25;
      final y1 = y0 - span * 0.72;
      final wave = math.sin((t * 1.8) + i * 2.1) * 16.0 * u;

      final p = Path()
        ..moveTo(baseX, y0)
        ..cubicTo(
          baseX + wave,
          y0 - (y0 - y1) * 0.35,
          baseX - wave,
          y0 - (y0 - y1) * 0.72,
          baseX + wave * 0.4,
          y1,
        );
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (20.0 + i * 4.0) * u
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFE7C2)
              .withValues(alpha: opacity * math.sin(ph * math.pi) * 0.22)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 16.0 * u),
      );
    }
  }

  Path _buildGlassCavityPath(double w, double h) {
    final path = Path();
    const steps = 36;
    final cx = _glassCx * w;
    final topY = _glassTopY * h;
    final botY = _glassBottomY * h;

    for (var i = 0; i <= steps; i++) {
      final y = topY + (botY - topY) * (i / steps);
      final x = cx + _glassHalfWidthAtY(y, w, h);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    for (var i = steps; i >= 0; i--) {
      final y = topY + (botY - topY) * (i / steps);
      final x = cx - _glassHalfWidthAtY(y, w, h);
      path.lineTo(x, y);
    }
    path.close();
    return path;
  }

  double _glassHalfWidthAtY(double y, double w, double h) {
    final topY = _glassTopY * h;
    final botY = _glassBottomY * h;
    final t = ((y - topY) / (botY - topY)).clamp(0.0, 1.0);
    if (t < 0.48) {
      return (_glassTopHw - (_glassTopHw - _glassMidHw) * (t / 0.48)) * w;
    }
    final bt = (t - 0.48) / 0.52;
    return _glassMidHw * w * math.sqrt(math.max(0.0, 1.0 - math.pow(bt, 2.25)));
  }

  /// Blonding progression: dark syrupy espresso early -> warm honey -> light amber late.
  Color _blondingColor(double p) {
    if (p < 0.35) {
      return Color.lerp(
        const Color(0xFF6B3111),
        const Color(0xFFB56624),
        p / 0.35,
      )!;
    }
    if (p < 0.72) {
      return Color.lerp(
        const Color(0xFFB56624),
        const Color(0xFFD8903D),
        (p - 0.35) / 0.37,
      )!;
    }
    return Color.lerp(
      const Color(0xFFD8903D),
      const Color(0xFFE9BA6E),
      ((p - 0.72) / 0.28).clamp(0.0, 1.0),
    )!;
  }

  double _pulse(double speed) =>
      paused ? 0.5 : 0.5 + 0.5 * math.sin(t * speed * math.pi * 2);

  double _smoothstep(double e0, double e1, double x) {
    final t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  @override
  bool shouldRepaint(covariant EspressoScenePainter oldDelegate) {
    return oldDelegate.state != state ||
        oldDelegate.progress != progress ||
        oldDelegate.flow != flow ||
        oldDelegate.yieldGrams != yieldGrams ||
        oldDelegate.paused != paused ||
        oldDelegate.t != t ||
        oldDelegate.dropPhase != dropPhase ||
        oldDelegate.intensity != intensity;
  }
}
