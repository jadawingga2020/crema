import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../analysis/extraction_analyzer.dart';
import '../../l10n/app_strings.dart';
import '../../l10n/localization.dart';
import '../../models/time_series.dart';
import '../../theme/app_theme.dart';
import 'chart_legend.dart';
import 'chart_viewport.dart';
import 'extraction_graph.dart' show axisMaxFor, niceStep;

/// Unified real-time multi-series extraction graph rendering Weight (g), Flow
/// Rate (g/s), optional real Pressure (bar), Target Range, First Drip and
/// critical markers inside one shared plot area on a single shot timeline.
///
/// Each metric keeps its own independent Y-axis scale and unit so different
/// quantities (g, g/s, bar) are never plotted on one misleading shared axis.
class MultiSeriesExtractionGraph extends StatefulWidget {
  const MultiSeriesExtractionGraph({
    super.key,
    required this.analysis,
    this.live = false,
    this.height = 206,
    this.expand = false,
    this.targetYield,
    this.firstDripTime,
  });

  final ExtractionAnalysis analysis;
  final bool live;
  final double height;
  final bool expand;

  /// Active recipe target yield in grams (e.g. `dose * ratio = 36.0 g`).
  /// When null, falls back to the analysis profile's complete target.
  final double? targetYield;

  /// Optional confirmed first-drip timestamp on the shared shot timeline
  /// (`T1 - T0`, seconds). Drawn as a labeled vertical marker.
  final double? firstDripTime;

  @override
  State<MultiSeriesExtractionGraph> createState() =>
      _MultiSeriesExtractionGraphState();
}

class _MultiSeriesExtractionGraphState
    extends State<MultiSeriesExtractionGraph> {
  static const double _leftPad = 38;
  static const double _rightPad = 36;
  static const double _topPad = 20;
  static const double _bottomPad = 22;

  ChartViewport? _viewport;
  double? _selectedElapsed;
  ChartViewport? _gestureStart;
  Offset? _gestureStartFocal;

  @override
  void didUpdateWidget(covariant MultiSeriesExtractionGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.analysis.isEmpty) {
      _viewport = null;
      _selectedElapsed = null;
    } else if (_selectedElapsed != null &&
        widget.analysis.maxTime > 0 &&
        _selectedElapsed! > widget.analysis.maxTime + 0.5) {
      _selectedElapsed = null;
    }
  }

  Rect _plotRect(Size size) {
    return Rect.fromLTRB(
      _leftPad,
      _topPad,
      math.max(_leftPad + 1, size.width - _rightPad),
      math.max(_topPad + 1, size.height - _bottomPad),
    );
  }

  double get _effectiveTarget {
    final t = widget.targetYield;
    if (t != null && t.isFinite && t > 0) return t;
    return widget.analysis.profile.complete.target;
  }

  ({double low, double high}) get _targetBand {
    final target = _effectiveTarget;
    final tol = math.max(0.5, target * 0.05);
    return (low: math.max(0.0, target - tol), high: target + tol);
  }

  double _totalMax() {
    var maxT = widget.analysis.maxTime;
    final fd = widget.firstDripTime;
    if (fd != null && fd.isFinite && fd > maxT) maxT = fd;
    return chartTotalMax(maxT);
  }

  ChartViewport _effectiveViewport(double totalMax) {
    final explicit = _viewport;
    if (explicit == null) return ChartViewport.full(totalMax);
    return explicit.clamped(totalMax);
  }

  int? _nearestIndex(double time) {
    final samples = widget.analysis.series;
    if (samples.isEmpty) return null;
    var best = 0;
    var bestDelta = double.infinity;
    for (var i = 0; i < samples.length; i++) {
      final d = (samples[i].elapsed - time).abs();
      if (d < bestDelta) {
        bestDelta = d;
        best = i;
      }
    }
    return best;
  }

  void _handleTap(TapUpDetails details, Size size, ChartViewport vp) {
    final plot = _plotRect(size);
    final dx = details.localPosition.dx;
    if (dx < plot.left - 10 || dx > plot.right + 10) {
      setState(() => _selectedElapsed = null);
      return;
    }
    final fraction = ((dx - plot.left) / plot.width).clamp(0.0, 1.0);
    final time = vp.timeAtFraction(fraction);
    final index = _nearestIndex(time);
    if (index == null) return;
    final elapsed = widget.analysis.series[index].elapsed;
    setState(() {
      _selectedElapsed = _selectedElapsed == elapsed ? null : elapsed;
    });
  }

  void _onScaleStart(ScaleStartDetails details, ChartViewport vp) {
    _gestureStart = vp;
    _gestureStartFocal = details.localFocalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails details, Size size, double totalMax) {
    final start = _gestureStart;
    if (start == null) return;
    final plot = _plotRect(size);
    final width = math.max(1.0, plot.width);
    final focalX = details.localFocalPoint.dx.clamp(plot.left, plot.right);

    ChartViewport next;
    if (details.pointerCount >= 2 || (details.scale - 1.0).abs() > 0.001) {
      final relX = ((focalX - plot.left) / width).clamp(0.0, 1.0);
      final focusTime = start.timeAtFraction(relX);
      final factor = details.scale.isFinite && details.scale > 0
          ? details.scale.clamp(0.05, 20.0).toDouble()
          : 1.0;
      final minSpan = math.min(2.0, totalMax);
      final span = (start.span / factor).clamp(minSpan, totalMax).toDouble();
      final newStart = focusTime - relX * span;
      next = ChartViewport(start: newStart, end: newStart + span)
          .clamped(totalMax);
    } else {
      final startFocalX = (_gestureStartFocal?.dx ?? details.localFocalPoint.dx)
          .clamp(plot.left, plot.right);
      final deltaPx = focalX - startFocalX;
      next = start.panBy(-deltaPx / width * start.span, totalMax: totalMax);
    }
    setState(() => _viewport = next);
  }

  void _resetViewport() {
    setState(() {
      _viewport = null;
      _selectedElapsed = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final analysis = widget.analysis;
    final target = _effectiveTarget;
    final targetBand = _targetBand;
    final totalMax = _totalMax();
    final viewport = _effectiveViewport(totalMax);
    final hasPressure = analysis.hasPressure;

    final weightPeak = analysis.series.fold<double>(
      0,
      (m, sample) => math.max(m, sample.weight),
    );
    final flowPeak = analysis.flows.fold<double>(0, math.max);
    final pressurePeak = analysis.series
        .map((e) => e.pressure)
        .whereType<double>()
        .fold<double>(0, math.max);

    final weightMax = axisMaxFor(math.max(weightPeak, targetBand.high));
    final flowMax = axisMaxFor(
      math.max(flowPeak, analysis.flowTargetBand.high),
    );
    final pressureMax = axisMaxFor(math.max(pressurePeak, 9.0));

    Widget paintAt(Size size) {
      final plot = _plotRect(size);
      final selectedElapsed = _selectedElapsed;
      final selectedIndex =
          selectedElapsed == null ? null : _nearestIndex(selectedElapsed);
      final selected =
          selectedIndex == null ? null : analysis.series[selectedIndex];
      final selectedFlow =
          selectedIndex == null ? null : analysis.flows[selectedIndex];

      Widget? tooltip;
      if (selected != null) {
        final fraction =
            ((selected.elapsed - viewport.start) / viewport.span)
                .clamp(0.0, 1.0);
        final x = plot.left + fraction * plot.width;
        const tipWidth = 152.0;
        final left = (x + 10 + tipWidth <= size.width - 4)
            ? x + 10
            : math.max(4.0, x - tipWidth - 10);
        tooltip = Positioned(
          left: left,
          top: plot.top + 4,
          width: tipWidth,
          child: IgnorePointer(
            child: _UnifiedTooltip(
              sample: selected,
              flow: selectedFlow ?? 0,
              targetYield: target,
              strings: s,
            ),
          ),
        );
      }

      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) => _handleTap(details, size, viewport),
                onDoubleTap: _resetViewport,
                onScaleStart: (details) => _onScaleStart(details, viewport),
                onScaleUpdate: (details) =>
                    _onScaleUpdate(details, size, totalMax),
                onScaleEnd: (_) {
                  _gestureStart = null;
                  _gestureStartFocal = null;
                },
                child: CustomPaint(
                  painter: _MultiSeriesPainter(
                    analysis: analysis,
                    plot: plot,
                    viewport: viewport,
                    weightMax: weightMax,
                    flowMax: flowMax,
                    pressureMax: pressureMax,
                    targetYield: target,
                    targetLow: targetBand.low,
                    targetHigh: targetBand.high,
                    hasPressure: hasPressure,
                    firstDripTime: widget.firstDripTime,
                    selectedTime: selected?.elapsed,
                    live: widget.live,
                    strings: s,
                  ),
                ),
              ),
            ),
          ),
          if (analysis.isEmpty)
            Positioned.fromRect(
              rect: plot,
              child: IgnorePointer(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.show_chart_rounded,
                        size: 20,
                        color: AppColors.textMuted.withValues(alpha: 0.7),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.chartEmpty,
                        style: AppType.caption.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (widget.live) ...[
                        const SizedBox(height: 2),
                        Text(
                          s.chartEmptyLive,
                          style: AppType.caption.copyWith(
                            fontSize: 9.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          if (!hasPressure)
            Positioned(
              right: _rightPad + 6,
              top: 3,
              child: IgnorePointer(
                child: Container(
                  key: const ValueKey('pressure-unavailable-badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: ProfilingColors.pressure.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.sensors_off_rounded,
                        size: 9.5,
                        color: ProfilingColors.pressure.withValues(alpha: 0.65),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        s.pressureUnavailable,
                        style: AppType.caption.copyWith(
                          fontSize: 8.0,
                          height: 1.0,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ?tooltip,
        ],
      );
    }

    final body = widget.expand
        ? LayoutBuilder(
            builder: (context, constraints) {
              final h = constraints.maxHeight.isFinite &&
                      constraints.maxHeight > 0
                  ? constraints.maxHeight
                  : widget.height;
              final w = constraints.maxWidth.isFinite &&
                      constraints.maxWidth > 0
                  ? constraints.maxWidth
                  : 320.0;
              return SizedBox(
                key: const ValueKey('extraction-graph-unified'),
                width: w,
                height: h,
                child: paintAt(Size(w, h)),
              );
            },
          )
        : SizedBox(
            key: const ValueKey('extraction-graph-unified'),
            height: widget.height,
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  paintAt(Size(constraints.maxWidth, widget.height)),
            ),
          );

    return body;
  }
}

class _UnifiedTooltip extends StatelessWidget {
  const _UnifiedTooltip({
    required this.sample,
    required this.flow,
    required this.targetYield,
    required this.strings,
  });

  final TimeSeriesSample sample;
  final double flow;
  final double targetYield;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final pressure = sample.pressure;
    return Container(
      key: const ValueKey('graph-tooltip'),
      padding: const EdgeInsets.fromLTRB(9, 7, 9, 7),
      decoration: BoxDecoration(
        color: const Color(0xF2181511),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.strokeStrong),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _row(
            s.tooltipTime,
            '${sample.elapsed.toStringAsFixed(1)} s',
            AppColors.cream,
          ),
          _row(
            s.tooltipWeight,
            '${sample.weight.toStringAsFixed(1)} g',
            ProfilingColors.weight,
          ),
          _row(
            s.tooltipFlow,
            '${flow.toStringAsFixed(2)} g/s',
            ProfilingColors.flow,
          ),
          _row(
            s.tooltipPressure,
            pressure == null
                ? s.unavailableValue
                : '${pressure.toStringAsFixed(1)} bar',
            pressure == null ? AppColors.textMuted : ProfilingColors.pressure,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 2),
            child: Divider(height: 1, color: AppColors.strokeSoft),
          ),
          _row(
            s.tooltipTarget,
            '${targetYield.toStringAsFixed(1)} g',
            ProfilingColors.target,
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.1),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.caption.copyWith(
                fontSize: 9,
                color: AppColors.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: AppType.mono.copyWith(fontSize: 10.5, color: color),
          ),
        ],
      ),
    );
  }
}

class _MultiSeriesPainter extends CustomPainter {
  _MultiSeriesPainter({
    required this.analysis,
    required this.plot,
    required this.viewport,
    required this.weightMax,
    required this.flowMax,
    required this.pressureMax,
    required this.targetYield,
    required this.targetLow,
    required this.targetHigh,
    required this.hasPressure,
    required this.firstDripTime,
    required this.selectedTime,
    required this.live,
    required this.strings,
  });

  final ExtractionAnalysis analysis;
  final Rect plot;
  final ChartViewport viewport;
  final double weightMax;
  final double flowMax;
  final double pressureMax;
  final double targetYield;
  final double targetLow;
  final double targetHigh;
  final bool hasPressure;
  final double? firstDripTime;
  final double? selectedTime;
  final bool live;
  final AppStrings strings;

  @override
  void paint(Canvas canvas, Size size) {
    final samples = analysis.series;
    final panelRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final rrect = RRect.fromRectAndRadius(panelRect, const Radius.circular(14));
    canvas.drawRRect(rrect, Paint()..color = ProfilingColors.panel);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.strokeSoft,
    );

    _paintAxisHeaders(canvas);
    _paintGridAndAxes(canvas);

    canvas.save();
    canvas.clipRect(plot);
    _paintTargetBand(canvas);
    _paintFirstDripMarker(canvas);
    _paintMarkers(canvas);
    if (samples.isNotEmpty) {
      // Layer order: pressure (green, real only) -> flow (blue) -> weight (amber)
      if (hasPressure) {
        _paintSeries(
          canvas,
          samples,
          valueOf: (i) => samples[i].pressure,
          yMax: pressureMax,
          color: ProfilingColors.pressure,
          fill: false,
          strokeWidth: 1.9,
        );
      }
      _paintSeries(
        canvas,
        samples,
        valueOf: (i) => i < analysis.flows.length ? analysis.flows[i] : null,
        yMax: flowMax,
        color: ProfilingColors.flow,
        fill: true,
        strokeWidth: 2.0,
      );
      _paintSeries(
        canvas,
        samples,
        valueOf: (i) => samples[i].weight,
        yMax: weightMax,
        color: ProfilingColors.weight,
        fill: true,
        strokeWidth: 2.3,
      );
      if (live) {
        _paintLiveCursor(canvas, samples);
      }
    }
    if (selectedTime != null && samples.isNotEmpty) {
      _paintSelection(canvas, samples);
    }
    canvas.restore();

    // Subtle crisp borders for left (Weight), right (Flow) and bottom (Time).
    final border = Paint()
      ..color = AppColors.stroke
      ..strokeWidth = 1;
    canvas.drawLine(plot.bottomLeft, plot.bottomRight, border);
    canvas.drawLine(
      plot.topLeft,
      plot.bottomLeft,
      Paint()
        ..color = ProfilingColors.weight.withValues(alpha: 0.32)
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      plot.topRight,
      plot.bottomRight,
      Paint()
        ..color = ProfilingColors.flow.withValues(alpha: 0.32)
        ..strokeWidth = 1,
    );
  }

  void _paintAxisHeaders(Canvas canvas) {
    final leftLabel = TextPainter(
      text: TextSpan(
        text: 'g',
        style: AppType.label.copyWith(
          fontSize: 8.5,
          letterSpacing: 0.6,
          color: ProfilingColors.weight,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    leftLabel.paint(canvas, Offset(plot.left - leftLabel.width - 6, 4));

    final rightLabel = TextPainter(
      text: TextSpan(
        text: hasPressure ? 'g/s · bar' : 'g/s',
        style: AppType.label.copyWith(
          fontSize: 8.5,
          letterSpacing: 0.4,
          color: ProfilingColors.flow,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    rightLabel.paint(canvas, Offset(plot.right + 4, 4));
  }

  void _paintGridAndAxes(Canvas canvas) {
    final gridPaint = Paint()
      ..color = ProfilingColors.grid
      ..strokeWidth = 1;
    final strongPaint = Paint()
      ..color = ProfilingColors.gridStrong
      ..strokeWidth = 1;

    // 4 clean horizontal grid divisions shared visually; each axis renders
    // its own independent values and unit scale.
    const divisions = 4;
    final wStep = weightMax / divisions;
    final fStep = flowMax / divisions;
    final wDec = wStep >= 1 ? 0 : 1;
    final fDec = fStep >= 1 ? 0 : 1;

    for (var i = 0; i <= divisions; i++) {
      final frac = i / divisions;
      final y = plot.bottom - frac * plot.height;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);

      final wText = (wStep * i).toStringAsFixed(wDec);
      final wTp = TextPainter(
        text: TextSpan(
          text: wText,
          style: AppType.caption.copyWith(
            fontSize: 8.5,
            height: 1,
            color: ProfilingColors.weight.withValues(alpha: 0.85),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      wTp.paint(canvas, Offset(plot.left - 5 - wTp.width, y - wTp.height / 2));

      final fText = (fStep * i).toStringAsFixed(fDec);
      final fTp = TextPainter(
        text: TextSpan(
          text: fText,
          style: AppType.caption.copyWith(
            fontSize: 8.5,
            height: 1,
            color: ProfilingColors.flow.withValues(alpha: 0.85),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      fTp.paint(canvas, Offset(plot.right + 5, y - fTp.height / 2));
    }

    // Subtle green pressure reference ticks inside the right edge ONLY when a
    // real pressure sensor supplies data.
    if (hasPressure) {
      final pStep = pressureMax / divisions;
      for (var i = 1; i <= divisions; i++) {
        final y = plot.bottom - (i / divisions) * plot.height;
        final pTp = TextPainter(
          text: TextSpan(
            text: '${(pStep * i).toStringAsFixed(0)}b',
            style: AppType.caption.copyWith(
              fontSize: 7.5,
              height: 1,
              color: ProfilingColors.pressure.withValues(alpha: 0.72),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        pTp.paint(canvas, Offset(plot.right - pTp.width - 3, y - pTp.height / 2));
      }
    }

    // Vertical time ticks (shared X-axis).
    final timeStep = niceStep(viewport.span / 4);
    final firstTick = (viewport.start / timeStep).ceil() * timeStep;
    var count = 0;
    for (var t = firstTick; t <= viewport.end + timeStep * 0.01; t += timeStep) {
      if (t < viewport.start - timeStep * 2) continue;
      count++;
      if (count > 24) break;
      final x = _xFor(t);
      if (x < plot.left - 0.5 || x > plot.right + 0.5) continue;
      final isMajor = ((t / timeStep).round() % 2 == 0);
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        isMajor ? strongPaint : gridPaint,
      );
      final decimals = timeStep >= 1 ? 0 : 1;
      final tp = TextPainter(
        text: TextSpan(
          text: '${t.toStringAsFixed(decimals)}s',
          style: AppType.caption.copyWith(
            fontSize: 8.5,
            height: 1,
            color: AppColors.textMuted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final lx = (x - tp.width / 2).clamp(plot.left, plot.right - tp.width);
      tp.paint(canvas, Offset(lx, plot.bottom + 5));
    }
  }

  double _xFor(double time) {
    final f = (time - viewport.start) / viewport.span;
    return plot.left + f.clamp(0.0, 1.0) * plot.width;
  }

  double _yFor(double value, double yMax) {
    final f = yMax <= 0 ? 0.0 : (value / yMax).clamp(0.0, 1.0);
    return plot.bottom - f * plot.height;
  }

  void _paintTargetBand(Canvas canvas) {
    final top = _yFor(targetHigh, weightMax);
    final bottom = _yFor(targetLow, weightMax);
    final band = Rect.fromLTRB(plot.left, top, plot.right, bottom);
    canvas.drawRect(
      band,
      Paint()..color = ProfilingColors.target.withValues(alpha: 0.11),
    );
    final edge = Paint()
      ..color = ProfilingColors.target.withValues(alpha: 0.48)
      ..strokeWidth = 1;
    _dashedLine(canvas, band.topLeft, band.topRight, edge, 4, 4);
    _dashedLine(canvas, band.bottomLeft, band.bottomRight, edge, 4, 4);

    // Subtle target yield label pinned at the left inside the band edge.
    final tp = TextPainter(
      text: TextSpan(
        text: '${targetYield.toStringAsFixed(1)} g',
        style: AppType.caption.copyWith(
          fontSize: 8.0,
          height: 1.0,
          color: ProfilingColors.target.withValues(alpha: 0.85),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Keep the target yield label clear of the top-right pressure badge when
    // the target sits near the top of the plot area.
    var ly = top - tp.height - 2;
    if (ly < plot.top + 2) ly = top + 3;
    if (!hasPressure && ly < plot.top + 18) {
      ly = math.min(plot.bottom - tp.height - 2, plot.top + 20);
    }
    tp.paint(canvas, Offset(plot.left + 4, ly));
  }

  void _paintFirstDripMarker(Canvas canvas) {
    final fd = firstDripTime;
    if (fd == null || !fd.isFinite || fd <= 0) return;
    if (fd < viewport.start || fd > viewport.end) return;
    final x = _xFor(fd);
    final paint = Paint()
      ..color = AppColors.amberSoft.withValues(alpha: 0.70)
      ..strokeWidth = 1.2;
    _dashedLine(
      canvas,
      Offset(x, plot.top),
      Offset(x, plot.bottom),
      paint,
      3,
      3,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: strings.firstDripShort,
        style: AppType.caption.copyWith(
          fontSize: 7.5,
          fontWeight: FontWeight.w600,
          height: 1.0,
          color: AppColors.amberSoft,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final lx = (x + 3).clamp(plot.left + 2, plot.right - tp.width - 2);
    tp.paint(canvas, Offset(lx, plot.top + 2));
  }

  void _paintMarkers(Canvas canvas) {
    final boundaryPaint = Paint()
      ..color = AppColors.cream.withValues(alpha: 0.16)
      ..strokeWidth = 1;
    final criticalPaint = Paint()
      ..color = ProfilingColors.critical.withValues(alpha: 0.85)
      ..strokeWidth = 1.4;
    for (final marker in analysis.markers) {
      if (marker.time < viewport.start || marker.time > viewport.end) continue;
      final x = _xFor(marker.time);
      if (marker.critical) {
        canvas.drawLine(
          Offset(x, plot.top),
          Offset(x, plot.bottom),
          criticalPaint,
        );
        final tri = Path()
          ..moveTo(x, plot.top)
          ..lineTo(x - 4, plot.top - 5)
          ..lineTo(x + 4, plot.top - 5)
          ..close();
        canvas.drawPath(tri, Paint()..color = ProfilingColors.critical);
      } else {
        _dashedLine(
          canvas,
          Offset(x, plot.top),
          Offset(x, plot.bottom),
          boundaryPaint,
          3,
          5,
        );
      }
    }
  }

  void _paintSeries(
    Canvas canvas,
    List<TimeSeriesSample> samples, {
    required double? Function(int index) valueOf,
    required double yMax,
    required Color color,
    required bool fill,
    required double strokeWidth,
  }) {
    final total = samples.length;
    final stride = math.max(1, (total / 420).ceil());
    final points = <Offset>[];
    final breaks = <int>[];
    var lastIdx = -2;

    for (var i = 0; i < total; i += stride) {
      final v = valueOf(i);
      if (v == null || !v.isFinite) continue;
      final t = samples[i].elapsed;
      if (t < viewport.start - viewport.span * 0.02) {
        lastIdx = i;
        continue;
      }
      if (t > viewport.end + viewport.span * 0.02) break;
      if (lastIdx != i - stride && points.isNotEmpty) {
        breaks.add(points.length);
      }
      points.add(Offset(_xFor(t), _yFor(v, yMax)));
      lastIdx = i;
    }

    if (stride > 1 && total > 0) {
      final last = total - 1;
      final v = valueOf(last);
      if (v != null && v.isFinite) {
        final t = samples[last].elapsed;
        if (t >= viewport.start && t <= viewport.end) {
          final off = Offset(_xFor(t), _yFor(v, yMax));
          if (points.isEmpty || (points.last - off).distance > 0.5) {
            if (lastIdx != last - stride && points.isNotEmpty) {
              breaks.add(points.length);
            }
            points.add(off);
          }
        }
      }
    }
    if (points.isEmpty) return;

    var start = 0;
    for (final end in [...breaks, points.length]) {
      if (end - start < 1) {
        start = end;
        continue;
      }
      final segment = points.sublist(start, end);
      final path = _smoothPath(segment);
      if (fill && segment.length > 1) {
        final area = Path.from(path)
          ..lineTo(segment.last.dx, plot.bottom)
          ..lineTo(segment.first.dx, plot.bottom)
          ..close();
        canvas.drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: 0.13),
                color.withValues(alpha: 0.0),
              ],
            ).createShader(plot),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color.withValues(alpha: 0.12),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
      if (segment.length == 1) {
        canvas.drawCircle(segment.first, 2.3, Paint()..color = color);
      }
      start = end;
    }
  }

  Path _smoothPath(List<Offset> points) {
    final path = Path();
    if (points.isEmpty) return path;
    path.moveTo(points.first.dx, points.first.dy);
    if (points.length == 1) return path;
    if (points.length == 2) {
      path.lineTo(points.last.dx, points.last.dy);
      return path;
    }
    for (var i = 1; i < points.length - 1; i++) {
      final p = points[i];
      final next = points[i + 1];
      path.quadraticBezierTo(
        p.dx,
        p.dy,
        (p.dx + next.dx) / 2,
        (p.dy + next.dy) / 2,
      );
    }
    path.lineTo(points.last.dx, points.last.dy);
    return path;
  }

  void _paintLiveCursor(Canvas canvas, List<TimeSeriesSample> samples) {
    final idx = samples.length - 1;
    final sample = samples[idx];
    if (sample.elapsed < viewport.start || sample.elapsed > viewport.end) {
      return;
    }
    final x = _xFor(sample.elapsed);
    _dashedLine(
      canvas,
      Offset(x, plot.top),
      Offset(x, plot.bottom),
      Paint()
        ..color = AppColors.amberSoft.withValues(alpha: 0.25)
        ..strokeWidth = 1,
      2,
      3,
    );

    void dot(double value, double yMax, Color color) {
      final center = Offset(x, _yFor(value, yMax));
      canvas.drawCircle(
        center,
        5.5,
        Paint()..color = color.withValues(alpha: 0.22),
      );
      canvas.drawCircle(center, 2.6, Paint()..color = color);
    }

    dot(sample.weight, weightMax, ProfilingColors.weight);
    if (idx < analysis.flows.length) {
      dot(analysis.flows[idx], flowMax, ProfilingColors.flow);
    }
    final p = sample.pressure;
    if (hasPressure && p != null && p.isFinite) {
      dot(p, pressureMax, ProfilingColors.pressure);
    }
  }

  void _paintSelection(Canvas canvas, List<TimeSeriesSample> samples) {
    final time = selectedTime!;
    if (time < viewport.start - 1e-6 || time > viewport.end + 1e-6) return;
    var bestIdx = 0;
    var bestDelta = double.infinity;
    for (var i = 0; i < samples.length; i++) {
      final d = (samples[i].elapsed - time).abs();
      if (d < bestDelta) {
        bestDelta = d;
        bestIdx = i;
      }
    }
    final sample = samples[bestIdx];
    final x = _xFor(sample.elapsed);
    _dashedLine(
      canvas,
      Offset(x, plot.top),
      Offset(x, plot.bottom),
      Paint()
        ..color = AppColors.cream.withValues(alpha: 0.50)
        ..strokeWidth = 1,
      3,
      3,
    );

    void ring(double value, double yMax, Color color) {
      final c = Offset(x, _yFor(value, yMax));
      canvas.drawCircle(c, 4.8, Paint()..color = ProfilingColors.panel);
      canvas.drawCircle(
        c,
        4.0,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color,
      );
    }

    ring(sample.weight, weightMax, ProfilingColors.weight);
    if (bestIdx < analysis.flows.length) {
      ring(analysis.flows[bestIdx], flowMax, ProfilingColors.flow);
    }
    final p = sample.pressure;
    if (hasPressure && p != null && p.isFinite) {
      ring(p, pressureMax, ProfilingColors.pressure);
    }
  }

  void _dashedLine(
    Canvas canvas,
    Offset a,
    Offset b,
    Paint paint,
    double dash,
    double gap,
  ) {
    final total = (b - a).distance;
    if (total <= 0) return;
    final dir = (b - a) / total;
    var travelled = 0.0;
    while (travelled < total) {
      final end = math.min(travelled + dash, total);
      canvas.drawLine(a + dir * travelled, a + dir * end, paint);
      travelled = end + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _MultiSeriesPainter old) {
    final oldLast = old.analysis.series.isEmpty ? null : old.analysis.series.last;
    final newLast = analysis.series.isEmpty ? null : analysis.series.last;
    return old.analysis.series.length != analysis.series.length ||
        oldLast?.elapsed != newLast?.elapsed ||
        oldLast?.weight != newLast?.weight ||
        oldLast?.pressure != newLast?.pressure ||
        old.analysis.markers.length != analysis.markers.length ||
        old.analysis.flowWindowSeconds != analysis.flowWindowSeconds ||
        old.plot != plot ||
        old.viewport != viewport ||
        old.weightMax != weightMax ||
        old.flowMax != flowMax ||
        old.pressureMax != pressureMax ||
        old.targetYield != targetYield ||
        old.targetLow != targetLow ||
        old.targetHigh != targetHigh ||
        old.hasPressure != hasPressure ||
        old.firstDripTime != firstDripTime ||
        old.selectedTime != selectedTime ||
        old.live != live ||
        old.strings.language != strings.language;
  }
}
