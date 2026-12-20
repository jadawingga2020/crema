import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../analysis/extraction_analyzer.dart';
import '../../l10n/app_strings.dart';
import '../../l10n/localization.dart';
import '../../models/time_series.dart';
import '../../theme/app_theme.dart';
import 'chart_legend.dart';
import 'chart_viewport.dart';

/// Which graph is shown by [ExtractionGraph].
enum GraphMode { weight, flow, pressure, compare }

const double _leftPad = 38;
const double _rightPad = 10;
const double _topPad = 18;
const double _bottomPad = 20;
const double _panelGap = 10;

/// Panel rectangles (title + plot + axis labels) inside the paint area.
List<Rect> graphPanelRects(Size size, int count) {
  final safeCount = math.max(1, count);
  final h = (size.height - _panelGap * (safeCount - 1)) / safeCount;
  return List.generate(safeCount, (i) {
    final top = i * (h + _panelGap);
    return Rect.fromLTWH(0, top, size.width, h);
  });
}

/// Plot rectangle inside one panel.
Rect graphPlotRect(Rect panel) => Rect.fromLTRB(
      panel.left + _leftPad,
      panel.top + _topPad,
      panel.right - _rightPad,
      panel.bottom - _bottomPad,
    );

class _PanelData {
  const _PanelData({
    required this.mode,
    required this.color,
    required this.axisLabel,
    required this.values,
    required this.yMax,
    required this.bandLow,
    required this.bandHigh,
    required this.fill,
  });

  final GraphMode mode;
  final Color color;
  final String axisLabel;

  /// One value per analysis sample; null for gaps (e.g. missing pressure).
  final List<double?> values;
  final double yMax;
  final double? bandLow;
  final double? bandHigh;
  final bool fill;
}

double niceStep(double raw) {
  if (!raw.isFinite || raw <= 0) return 1;
  final exponent = (math.log(raw) / math.ln10).floor();
  final magnitude = math.pow(10, exponent).toDouble();
  final n = raw / magnitude;
  double nice;
  if (n <= 1) {
    nice = 1;
  } else if (n <= 2) {
    nice = 2;
  } else if (n <= 2.5) {
    nice = 2.5;
  } else if (n <= 5) {
    nice = 5;
  } else {
    nice = 10;
  }
  return nice * magnitude;
}

double axisMaxFor(double maxValue) {
  final safe = maxValue.isFinite && maxValue > 0 ? maxValue : 0.0;
  final raw = math.max(safe * 1.06, 0.02);
  final step = niceStep(raw / 4);
  return (raw / step).ceil() * step;
}

String _tickLabel(double value, double step) {
  final decimals = step >= 1
      ? 0
      : step >= 0.5
          ? 1
          : step >= 0.1
              ? 1
              : 2;
  return value.toStringAsFixed(decimals);
}

class ExtractionGraph extends StatefulWidget {
  const ExtractionGraph({
    super.key,
    required this.analysis,
    this.live = false,
    this.mode = GraphMode.weight,
    this.singleHeight = 196,
    this.comparePanelHeight = 124,
  });

  final ExtractionAnalysis analysis;
  final bool live;
  final GraphMode mode;
  final double singleHeight;
  final double comparePanelHeight;

  @override
  State<ExtractionGraph> createState() => _ExtractionGraphState();
}

class _ExtractionGraphState extends State<ExtractionGraph> {
  /// Null means "follow the full shot range", which keeps a live graph pinned
  /// to the newest sample until the user zooms or pans.
  ChartViewport? _viewport;
  double? _selectedElapsed;

  ChartViewport? _gestureStart;
  Offset? _gestureStartFocal;

  @override
  void didUpdateWidget(covariant ExtractionGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.analysis.isEmpty) {
      _viewport = null;
      _selectedElapsed = null;
    } else if (oldWidget.analysis.series.length !=
        widget.analysis.series.length) {
      // Sample selection follows timestamps; clear it only if the sample is
      // no longer near the recorded time.
      final selected = _selectedElapsed;
      if (selected != null && widget.analysis.maxTime > 0 &&
          selected > widget.analysis.maxTime + 0.5) {
        _selectedElapsed = null;
      }
    }
  }

  int get _panelCount => widget.mode == GraphMode.compare ? 3 : 1;

  double get _height => widget.mode == GraphMode.compare
      ? widget.comparePanelHeight * 3 + _panelGap * 2
      : widget.singleHeight;

  double _totalMax() => chartTotalMax(widget.analysis.maxTime);

  ChartViewport _effectiveViewport(double totalMax) {
    final explicit = _viewport;
    if (explicit == null) return ChartViewport.full(totalMax);
    return explicit.clamped(totalMax);
  }

  List<_PanelData> _panels(AppStrings s) {
    final a = widget.analysis;
    final samples = a.series;
    final weightValues = <double?>[for (final sample in samples) sample.weight];
    final flowValues = <double?>[for (final i in a.flows) i];
    final pressureValues = <double?>[
      for (final sample in samples) sample.pressure,
    ];

    final weightBand = a.weightTargetBand;
    final flowBand = a.flowTargetBand;
    double maxOf(List<double?> values) =>
        values.whereType<double>().fold<double>(0, math.max);

    final weightMax = axisMaxFor(math.max(maxOf(weightValues), weightBand.high));
    final flowMax = axisMaxFor(math.max(maxOf(flowValues), flowBand.high));
    final pressureMax = axisMaxFor(math.max(maxOf(pressureValues), 9.0));

    final weight = _PanelData(
      mode: GraphMode.weight,
      color: ProfilingColors.weight,
      axisLabel: s.chartAxisWeight,
      values: weightValues,
      yMax: weightMax,
      bandLow: weightBand.low,
      bandHigh: weightBand.high,
      fill: true,
    );
    final flow = _PanelData(
      mode: GraphMode.flow,
      color: ProfilingColors.flow,
      axisLabel: s.chartAxisFlow,
      values: flowValues,
      yMax: flowMax,
      bandLow: flowBand.low,
      bandHigh: flowBand.high,
      fill: true,
    );
    final pressure = _PanelData(
      mode: GraphMode.pressure,
      color: ProfilingColors.pressure,
      axisLabel: s.chartAxisPressure,
      values: pressureValues,
      yMax: pressureMax,
      bandLow: null,
      bandHigh: null,
      fill: false,
    );

    switch (widget.mode) {
      case GraphMode.weight:
        return [weight];
      case GraphMode.flow:
        return [flow];
      case GraphMode.pressure:
        return [pressure];
      case GraphMode.compare:
        return [weight, flow, pressure];
    }
  }

  int? _nearestIndex(double time) {
    final samples = widget.analysis.series;
    if (samples.isEmpty) return null;
    var best = 0;
    var bestDelta = double.infinity;
    for (var i = 0; i < samples.length; i++) {
      final delta = (samples[i].elapsed - time).abs();
      if (delta < bestDelta) {
        bestDelta = delta;
        best = i;
      }
    }
    return best;
  }

  void _handleTap(TapUpDetails details, Size size, ChartViewport vp) {
    final panels = graphPanelRects(size, _panelCount);
    final plot = graphPlotRect(panels.first);
    final dx = details.localPosition.dx;
    if (dx < plot.left - 12 || dx > plot.right + 12) {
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
    final panels = graphPanelRects(size, _panelCount);
    final plot = graphPlotRect(panels.first);
    final width = math.max(1.0, plot.width);
    final focalX = details.localFocalPoint.dx.clamp(plot.left, plot.right);

    ChartViewport next;
    if (details.pointerCount >= 2 || (details.scale - 1.0).abs() > 0.001) {
      // Pinch: zoom around the focal time using the gesture's start span.
      final relativeX = ((focalX - plot.left) / width).clamp(0.0, 1.0);
      final focusTime = start.timeAtFraction(relativeX);
      final factor = details.scale.isFinite && details.scale > 0
          ? details.scale.clamp(0.05, 20.0).toDouble()
          : 1.0;
      final minSpan = math.min(2.0, totalMax);
      final span = (start.span / factor).clamp(minSpan, totalMax).toDouble();
      final newStart = focusTime - relativeX * span;
      next = ChartViewport(start: newStart, end: newStart + span)
          .clamped(totalMax);
    } else {
      // One finger drag: pan the visible window from the gesture start point.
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
    final panels = _panels(s);
    final totalMax = _totalMax();
    final viewport = _effectiveViewport(totalMax);
    final height = _height;
    final hasPressure = analysis.hasPressure;
    final showPressurePlaceholder =
        !hasPressure && (widget.mode == GraphMode.pressure || widget.mode == GraphMode.compare);

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, height);
          final panelRects = graphPanelRects(size, panels.length);
          final pressurePanelIndex = widget.mode == GraphMode.pressure
              ? 0
              : (widget.mode == GraphMode.compare ? 2 : -1);
          final pressurePlot =
              pressurePanelIndex >= 0 ? graphPlotRect(panelRects[pressurePanelIndex]) : null;

          final selectedElapsed = _selectedElapsed;
          final selectedIndex =
              selectedElapsed == null ? null : _nearestIndex(selectedElapsed);
          final selected =
              selectedIndex == null ? null : analysis.series[selectedIndex];
          final selectedTime = selected?.elapsed;
          final selectedFlow = selectedIndex == null
              ? null
              : analysis.flows[selectedIndex];

          Widget? tooltip;
          if (selected != null) {
            final plot = graphPlotRect(panelRects.first);
            final fraction =
                ((selected.elapsed - viewport.start) / viewport.span).clamp(0.0, 1.0);
            final x = plot.left + fraction * plot.width;
            const tipWidth = 142.0;
            final left = (x + 10 + tipWidth <= size.width - 4)
                ? x + 10
                : math.max(4.0, x - tipWidth - 10);
            tooltip = Positioned(
              left: left,
              top: 6,
              width: tipWidth,
              child: IgnorePointer(
                child: _GraphTooltip(
                  sample: selected,
                  flow: selectedFlow ?? 0,
                  strings: s,
                ),
              ),
            );
          }

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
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
                    painter: _ExtractionGraphPainter(
                      analysis: analysis,
                      panels: panels,
                      panelRects: panelRects,
                      viewport: viewport,
                      strings: s,
                      selectedTime: selectedTime,
                      live: widget.live,
                    ),
                  ),
                ),
              ),
              if (analysis.isEmpty)
                Positioned.fill(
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
                          const SizedBox(height: 5),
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
              if (showPressurePlaceholder && pressurePlot != null)
                Positioned(
                  left: pressurePlot.left + 8,
                  top: pressurePlot.top,
                  width: math.max(0, pressurePlot.width - 16),
                  height: pressurePlot.height,
                  child: IgnorePointer(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.sensors_off_rounded,
                              size: 18,
                              color: ProfilingColors.pressure.withValues(alpha: 0.55),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.notConnected,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.caption.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              s.pressureSensorMissing,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.caption.copyWith(
                                fontSize: 9,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ?tooltip,
            ],
          );
        },
      ),
    );
  }
}

class _GraphTooltip extends StatelessWidget {
  const _GraphTooltip({
    required this.sample,
    required this.flow,
    required this.strings,
  });

  final TimeSeriesSample sample;
  final double flow;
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
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _row(s.tooltipTime, '${sample.elapsed.toStringAsFixed(1)} s',
              AppColors.cream),
          _row(s.tooltipWeight, '${sample.weight.toStringAsFixed(1)} g',
              ProfilingColors.weight),
          _row(s.tooltipFlow, '${flow.toStringAsFixed(2)} g/s',
              ProfilingColors.flow),
          _row(
            s.tooltipPressure,
            pressure == null ? '—' : '${pressure.toStringAsFixed(1)} bar',
            pressure == null ? AppColors.textMuted : ProfilingColors.pressure,
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.2),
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

class _ExtractionGraphPainter extends CustomPainter {
  _ExtractionGraphPainter({
    required this.analysis,
    required this.panels,
    required this.panelRects,
    required this.viewport,
    required this.strings,
    required this.selectedTime,
    required this.live,
  });

  final ExtractionAnalysis analysis;
  final List<_PanelData> panels;
  final List<Rect> panelRects;
  final ChartViewport viewport;
  final AppStrings strings;
  final double? selectedTime;
  final bool live;

  @override
  void paint(Canvas canvas, Size size) {
    final samples = analysis.series;
    final showTimeLabelsOnLast = true;
    for (var p = 0; p < panels.length; p++) {
      final panel = panels[p];
      final rect = panelRects[p];
      final plot = graphPlotRect(rect);
      final paintBg = Paint()..color = ProfilingColors.panel;
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(14));
      canvas.drawRRect(rrect, paintBg);
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = AppColors.strokeSoft,
      );

      _paintTitle(canvas, panel, rect);
      _paintGridAndAxes(
        canvas,
        panel,
        plot,
        showTimeAxis: showTimeLabelsOnLast && p == panels.length - 1,
      );

      canvas.save();
      canvas.clipRect(plot);
      _paintTargetBand(canvas, panel, plot);
      _paintMarkers(canvas, plot);
      if (samples.isNotEmpty) {
        _paintSeries(canvas, panel, plot, samples);
      }
      if (selectedTime != null) {
        _paintSelection(canvas, panel, plot, samples);
      }
      if (live && samples.isNotEmpty) {
        _paintLiveHead(canvas, panel, plot, samples);
      }
      canvas.restore();

      // Axis border lines (subtle).
      final axisPaint = Paint()
        ..color = AppColors.stroke
        ..strokeWidth = 1;
      canvas.drawLine(plot.bottomLeft, plot.bottomRight, axisPaint);
      canvas.drawLine(plot.topLeft, plot.bottomLeft, axisPaint);
    }
  }

  void _paintTitle(Canvas canvas, _PanelData panel, Rect rect) {
    final tp = TextPainter(
      text: TextSpan(
        text: panel.axisLabel,
        style: AppType.label.copyWith(
          fontSize: 8.5,
          letterSpacing: 1.2,
          color: panel.color.withValues(alpha: 0.9),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: math.max(0, rect.width - _leftPad - _rightPad));
    tp.paint(canvas, Offset(rect.left + 11, rect.top + 4));
  }

  void _paintGridAndAxes(
    Canvas canvas,
    _PanelData panel,
    Rect plot, {
    required bool showTimeAxis,
  }) {
    final yStep = niceStep(panel.yMax / 4);
    final yDecimals = yStep >= 1
        ? 0
        : yStep >= 0.5
            ? 1
            : yStep >= 0.1
                ? 1
                : 2;
    final gridPaint = Paint()
      ..color = ProfilingColors.grid
      ..strokeWidth = 1;
    final strongPaint = Paint()
      ..color = ProfilingColors.gridStrong
      ..strokeWidth = 1;

    // Horizontal grid + y labels.
    for (var v = 0.0; v <= panel.yMax + yStep * 0.01; v += yStep) {
      final y = _yFor(v, panel.yMax, plot);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: v.toStringAsFixed(yDecimals),
          style: AppType.caption.copyWith(
            fontSize: 8.5,
            height: 1,
            color: AppColors.textMuted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(plot.left - 5 - tp.width, y - tp.height / 2));
    }

    // Vertical time grid.
    final timeStep = niceStep(viewport.span / 4);
    final firstTick = (viewport.start / timeStep).ceil() * timeStep;
    final tickPaint = Paint()
      ..color = ProfilingColors.grid
      ..strokeWidth = 1;
    var count = 0;
    for (var t = firstTick; t <= viewport.end + timeStep * 0.01; t += timeStep) {
      if (t < viewport.start - timeStep * 2) continue;
      count++;
      if (count > 24) break;
      final x = _xFor(t, plot);
      if (x < plot.left - 0.5 || x > plot.right + 0.5) continue;
      final isMajor = ((t / timeStep).round() % 2 == 0);
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        isMajor ? strongPaint : tickPaint,
      );
      if (showTimeAxis) {
        final tp = TextPainter(
          text: TextSpan(
            text: _tickLabel(t, timeStep),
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
  }

  double _xFor(double time, Rect plot) {
    final fraction = (time - viewport.start) / viewport.span;
    return plot.left + fraction.clamp(0.0, 1.0) * plot.width;
  }

  double _yFor(double value, double yMax, Rect plot) {
    final f = yMax <= 0 ? 0.0 : (value / yMax).clamp(0.0, 1.0);
    return plot.bottom - f * plot.height;
  }

  void _paintTargetBand(Canvas canvas, _PanelData panel, Rect plot) {
    final low = panel.bandLow;
    final high = panel.bandHigh;
    if (low == null || high == null) return;
    final top = _yFor(high, panel.yMax, plot);
    final bottom = _yFor(low, panel.yMax, plot);
    final band = Rect.fromLTRB(plot.left, top, plot.right, bottom);
    canvas.drawRect(
      band,
      Paint()..color = ProfilingColors.target.withValues(alpha: 0.10),
    );
    final edge = Paint()
      ..color = ProfilingColors.target.withValues(alpha: 0.48)
      ..strokeWidth = 1;
    _dashedLine(canvas, band.topLeft, band.topRight, edge, 4, 4);
    _dashedLine(canvas, band.bottomLeft, band.bottomRight, edge, 4, 4);
  }

  void _paintMarkers(Canvas canvas, Rect plot) {
    final boundaryPaint = Paint()
      ..color = AppColors.cream.withValues(alpha: 0.22)
      ..strokeWidth = 1;
    final criticalPaint = Paint()
      ..color = ProfilingColors.critical.withValues(alpha: 0.85)
      ..strokeWidth = 1.4;
    for (final marker in analysis.markers) {
      if (marker.time < viewport.start || marker.time > viewport.end) continue;
      final x = _xFor(marker.time, plot);
      if (marker.critical) {
        canvas.drawLine(
          Offset(x, plot.top),
          Offset(x, plot.bottom),
          criticalPaint,
        );
        final tri = Path()
          ..moveTo(x, plot.top)
          ..lineTo(x - 4, plot.top - 6)
          ..lineTo(x + 4, plot.top - 6)
          ..close();
        canvas.drawPath(tri, Paint()..color = ProfilingColors.critical);
      } else {
        _dashedLine(
          canvas,
          Offset(x, plot.top),
          Offset(x, plot.bottom),
          boundaryPaint,
          3,
          4,
        );
      }
    }
  }

  void _paintSeries(
    Canvas canvas,
    _PanelData panel,
    Rect plot,
    List<TimeSeriesSample> samples,
  ) {
    final total = samples.length;
    final stride = math.max(1, (total / 420).ceil());
    final color = panel.color;

    final points = <Offset>[];
    final segmentBreaks = <int>[];
    var lastIndex = -2;
    for (var i = 0; i < total; i += stride) {
      final value = i < panel.values.length ? panel.values[i] : null;
      if (value == null) continue;
      final t = samples[i].elapsed;
      if (t < viewport.start - viewport.span * 0.02) {
        // Keep one point before the window so the curve enters smoothly.
        lastIndex = i;
        continue;
      }
      if (t > viewport.end + viewport.span * 0.02) break;
      if (lastIndex != i - stride && points.isNotEmpty) {
        segmentBreaks.add(points.length);
      }
      points.add(Offset(
        _xFor(t, plot),
        _yFor(value, panel.yMax, plot),
      ));
      lastIndex = i;
    }
    // Ensure the latest sample is included at the right edge.
    if (stride > 1 && total > 0) {
      final last = total - 1;
      final value = last < panel.values.length ? panel.values[last] : null;
      if (value != null) {
        final t = samples[last].elapsed;
        if (t >= viewport.start && t <= viewport.end) {
          final offset = Offset(_xFor(t, plot), _yFor(value, panel.yMax, plot));
          if (points.isEmpty || (points.last - offset).distance > 0.5) {
            if (lastIndex != last - stride && points.isNotEmpty) {
              segmentBreaks.add(points.length);
            }
            points.add(offset);
          }
        }
      }
    }
    if (points.isEmpty) return;

    // Split on gaps (null values) so pressure never connects across a gap.
    var start = 0;
    final breaks = [...segmentBreaks, points.length];
    for (final end in breaks) {
      if (end - start < 1) {
        start = end;
        continue;
      }
      final segment = points.sublist(start, end);
      final path = _smoothPath(segment);
      if (panel.fill && segment.length > 1) {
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
                color.withValues(alpha: 0.18),
                color.withValues(alpha: 0.0),
              ],
            ).createShader(plot),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color.withValues(alpha: 0.12),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.1
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
      if (segment.length == 1) {
        canvas.drawCircle(
          segment.first,
          2.4,
          Paint()..color = color,
        );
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
      final mid = Offset((p.dx + next.dx) / 2, (p.dy + next.dy) / 2);
      path.quadraticBezierTo(p.dx, p.dy, mid.dx, mid.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    return path;
  }

  void _paintSelection(
    Canvas canvas,
    _PanelData panel,
    Rect plot,
    List<TimeSeriesSample> samples,
  ) {
    final time = selectedTime!;
    if (samples.isEmpty) return;
    if (time < viewport.start - 1e-6 || time > viewport.end + 1e-6) return;
    var bestIndex = 0;
    var bestDelta = double.infinity;
    for (var i = 0; i < samples.length; i++) {
      final delta = (samples[i].elapsed - time).abs();
      if (delta < bestDelta) {
        bestDelta = delta;
        bestIndex = i;
      }
    }
    final sample = samples[bestIndex];
    final x = _xFor(sample.elapsed, plot);
    _dashedLine(
      canvas,
      Offset(x, plot.top),
      Offset(x, plot.bottom),
      Paint()
        ..color = AppColors.cream.withValues(alpha: 0.45)
        ..strokeWidth = 1,
      3,
      3,
    );
    final value = bestIndex < panel.values.length ? panel.values[bestIndex] : null;
    if (value == null) return;
    final y = _yFor(value, panel.yMax, plot);
    canvas.drawCircle(Offset(x, y), 4.6, Paint()..color = ProfilingColors.panel);
    canvas.drawCircle(
      Offset(x, y),
      4.0,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = panel.color,
    );
  }

  void _paintLiveHead(
    Canvas canvas,
    _PanelData panel,
    Rect plot,
    List<TimeSeriesSample> samples,
  ) {
    final lastIndex = samples.length - 1;
    final sample = samples[lastIndex];
    if (sample.elapsed < viewport.start || sample.elapsed > viewport.end) return;
    final value = lastIndex < panel.values.length ? panel.values[lastIndex] : null;
    if (value == null) return;
    final center = Offset(
      _xFor(sample.elapsed, plot),
      _yFor(value, panel.yMax, plot),
    );
    canvas.drawCircle(
      center,
      5.5,
      Paint()..color = panel.color.withValues(alpha: 0.22),
    );
    canvas.drawCircle(center, 2.6, Paint()..color = panel.color);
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
  bool shouldRepaint(covariant _ExtractionGraphPainter oldDelegate) {
    return oldDelegate.analysis != analysis ||
        oldDelegate.viewport != viewport ||
        oldDelegate.selectedTime != selectedTime ||
        oldDelegate.live != live ||
        oldDelegate.strings.language != strings.language ||
        oldDelegate.panels.length != panels.length ||
        oldDelegate.panelRects.length != panelRects.length ||
        oldDelegate.panelRects.first != panelRects.first ||
        oldDelegate.panelRects.last != panelRects.last;
  }
}
