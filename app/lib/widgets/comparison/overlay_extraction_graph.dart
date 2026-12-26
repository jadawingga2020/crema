import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../analysis/comparison_graph_data.dart';
import '../../l10n/localization.dart';
import '../../theme/comparison_theme.dart';

/// Which curves are shown in the overlay graph.
enum ComparisonGraphMode { weight, flow, both }

/// One Y axis with a rounded upper bound and evenly spaced ticks.
class ComparisonAxisScale {
  const ComparisonAxisScale({
    required this.max,
    required this.step,
    required this.divisions,
  });

  final double max;
  final double step;
  final int divisions;

  /// Rounds [rawMax] up to a readable tick step for [divisions] intervals.
  factory ComparisonAxisScale.fit(double rawMax, {int divisions = 4}) {
    final safeDivisions = math.max(1, divisions);
    final safe = rawMax.isFinite && rawMax > 0 ? rawMax : 1.0;
    final rawStep = safe / safeDivisions;
    final exponent = (math.log(rawStep) / math.ln10).floor();
    final base = math.pow(10, exponent).toDouble();
    final fraction = rawStep / base;
    final niceFraction = fraction <= 1
        ? 1.0
        : fraction <= 2
            ? 2.0
            : fraction <= 2.5
                ? 2.5
                : fraction <= 5
                    ? 5.0
                    : 10.0;
    final step = niceFraction * base;
    return ComparisonAxisScale(
      max: step * safeDivisions,
      step: step,
      divisions: safeDivisions,
    );
  }

  double valueAt(int index) => step * index;

  int get _decimals {
    for (var digits = 0; digits <= 3; digits++) {
      final power = math.pow(10, digits);
      final scaled = step * power;
      if ((scaled - scaled.roundToDouble()).abs() < 1e-6) return digits;
    }
    return 2;
  }

  String formatTick(double value) {
    if (!value.isFinite) return '—';
    return value.toStringAsFixed(_decimals);
  }
}

/// Localized labels passed to the painter so text rendering is testable
/// without depending on a widget context inside the canvas callback.
class OverlayGraphAxisLabels {
  const OverlayGraphAxisLabels({
    required this.weight,
    required this.flow,
    required this.pressure,
    required this.time,
    required this.firstDrip,
  });

  final String weight;
  final String flow;
  final String pressure;
  final String time;
  final String firstDrip;
}

/// Overlay graph for two saved shots: Weight and/or Flow on a shared time
/// axis, with separate Y axes and units. Pressure is only drawn when the
/// saved samples contain real pressure readings.
class OverlayExtractionGraph extends StatefulWidget {
  const OverlayExtractionGraph({
    super.key,
    required this.data,
    this.initialMode = ComparisonGraphMode.both,
  });

  final ComparisonGraphData data;
  final ComparisonGraphMode initialMode;

  @override
  State<OverlayExtractionGraph> createState() => _OverlayExtractionGraphState();
}

class _OverlayExtractionGraphState extends State<OverlayExtractionGraph> {
  late ComparisonGraphMode _mode;
  bool _showA = true;
  bool _showB = true;
  double? _inspectTime;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void didUpdateWidget(covariant OverlayExtractionGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data && _inspectTime != null) {
      if (_inspectTime! > widget.data.maxTime) {
        _inspectTime = null;
      }
    }
  }

  void _updateInspect(Offset localPosition, double width) {
    const leftGutter = OverlayGraphPainter.leftGutter;
    const rightGutter = OverlayGraphPainter.rightGutter;
    final plotWidth = width - leftGutter - rightGutter;
    if (plotWidth <= 10) return;
    final fraction = ((localPosition.dx - leftGutter) / plotWidth)
        .clamp(0.0, 1.0)
        .toDouble();
    final tScale = ComparisonAxisScale.fit(widget.data.maxTime);
    final rawTime = fraction * tScale.max;
    final nearest = _nearestAnySampleTime(rawTime);
    if (nearest == null) return;
    if (_inspectTime == null || (nearest - _inspectTime!).abs() > 1e-4) {
      setState(() => _inspectTime = nearest);
    }
  }

  double? _nearestAnySampleTime(double target) {
    ComparisonGraphSample? pick(ComparisonGraphSeries s) =>
        OverlayGraphPainter.nearestSample(s, target);
    final sa = _showA ? pick(widget.data.a) : null;
    final sb = _showB ? pick(widget.data.b) : null;
    if (sa == null && sb == null) return null;
    if (sa == null) return sb!.time;
    if (sb == null) return sa.time;
    return (sa.time - target).abs() <= (sb.time - target).abs()
        ? sa.time
        : sb.time;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final data = widget.data;
    if (data.isEmpty) {
      return Container(
        key: const ValueKey('comparison-graph-empty'),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        decoration: BoxDecoration(
          color: ComparisonColors.panel2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ComparisonColors.chartBorder),
        ),
        child: Column(
          children: [
            const Icon(
              LucideIcons.lineChart,
              size: 26,
              color: ComparisonColors.muted,
            ),
            const SizedBox(height: 10),
            Text(
              s.comparisonGraphEmptyTitle,
              textAlign: TextAlign.center,
              style: ComparisonType.cardTitle,
            ),
            const SizedBox(height: 5),
            Text(
              s.comparisonGraphEmptyBody,
              textAlign: TextAlign.center,
              style: ComparisonType.caption,
            ),
          ],
        ),
      );
    }

    final labels = OverlayGraphAxisLabels(
      weight: s.comparisonAxisWeight,
      flow: s.comparisonAxisFlow,
      pressure: s.comparisonAxisPressure,
      time: s.comparisonAxisTime,
      firstDrip: s.comparisonFirstDripLabel,
    );

    final notes = <String>[];
    if (data.alignmentMixed) notes.add(s.comparisonGraphNoteMixed);
    final hasShotStart = data.a.alignment ==
            ComparisonAlignment.shotStartFallback ||
        data.b.alignment == ComparisonAlignment.shotStartFallback;
    final hasElapsedFallback = data.a.alignment ==
            ComparisonAlignment.firstDripElapsedFallback ||
        data.b.alignment == ComparisonAlignment.firstDripElapsedFallback;
    if (data.alignmentMixed) {
      if (hasShotStart) {
        notes.add(s.comparisonGraphNoteShotStart);
      } else if (hasElapsedFallback) {
        notes.add(s.comparisonGraphNoteFirstDripElapsed);
      }
    } else {
      switch (data.a.alignment) {
        case ComparisonAlignment.firstDripTimestamp:
          notes.add(s.comparisonGraphNoteFirstDripTimestamp);
          break;
        case ComparisonAlignment.firstDripElapsedFallback:
          notes.add(s.comparisonGraphNoteFirstDripElapsed);
          break;
        case ComparisonAlignment.shotStartFallback:
          notes.add(s.comparisonGraphNoteShotStart);
          break;
      }
    }
    final hasWarning = data.anyFallback || data.alignmentMixed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 7,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _LegendDot(
              key: const ValueKey('comparison-toggle-a'),
              color: ComparisonColors.amber,
              label: s.comparisonLegendShotA,
              active: _showA,
              onTap: () => setState(() => _showA = !_showA),
            ),
            _LegendDot(
              key: const ValueKey('comparison-toggle-b'),
              color: ComparisonColors.blue,
              label: s.comparisonLegendShotB,
              active: _showB,
              onTap: () => setState(() => _showB = !_showB),
            ),
            if (data.hasPressure)
              _LegendDot(
                color: ComparisonColors.green,
                label: s.comparisonPressureRecorded,
                active: true,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _ModePill(
                key: const ValueKey('comparison-mode-weight'),
                label: s.comparisonModeWeight,
                active: _mode == ComparisonGraphMode.weight,
                onTap: () =>
                    setState(() => _mode = ComparisonGraphMode.weight),
              ),
              _ModePill(
                key: const ValueKey('comparison-mode-flow'),
                label: s.comparisonModeFlow,
                active: _mode == ComparisonGraphMode.flow,
                onTap: () => setState(() => _mode = ComparisonGraphMode.flow),
              ),
              _ModePill(
                key: const ValueKey('comparison-mode-both'),
                label: s.comparisonModeBoth,
                active: _mode == ComparisonGraphMode.both,
                onTap: () => setState(() => _mode = ComparisonGraphMode.both),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: ComparisonColors.chartBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ComparisonColors.chartBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return GestureDetector(
                key: const ValueKey('comparison-graph-gesture'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) =>
                    _updateInspect(details.localPosition, width),
                onHorizontalDragStart: (details) =>
                    _updateInspect(details.localPosition, width),
                onHorizontalDragUpdate: (details) =>
                    _updateInspect(details.localPosition, width),
                child: SizedBox(
                  width: double.infinity,
                  height: data.hasPressure ? 300 : 250,
                  child: CustomPaint(
                    key: const ValueKey('comparison-graph-canvas'),
                    painter: OverlayGraphPainter(
                      data: data,
                      mode: _mode,
                      labels: labels,
                      showA: _showA,
                      showB: _showB,
                      inspectTime: _inspectTime,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        _InspectReadout(
          data: data,
          mode: _mode,
          showA: _showA,
          showB: _showB,
          inspectTime: _inspectTime,
          onClear: _inspectTime == null
              ? null
              : () => setState(() => _inspectTime = null),
        ),
        if (data.hasFirstDripMarker) ...[
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                width: 18,
                height: 1,
                color: ComparisonColors.marker,
              ),
              Text(
                '${s.comparisonFirstDripLabel} · 0 s',
                key: const ValueKey('comparison-first-drip-marker'),
                style: ComparisonType.label.copyWith(
                  color: ComparisonColors.markerText,
                  fontSize: 9,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        ],
        if ((!data.a.isEmpty && data.b.isEmpty) ||
            (data.a.isEmpty && !data.b.isEmpty)) ...[
          const SizedBox(height: 8),
          _GraphWarning(
            text: s.comparisonGraphMissingShot(data.a.isEmpty),
          ),
        ],
        const SizedBox(height: 8),
        for (final note in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: hasWarning
                ? _GraphWarning(text: note)
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(
                          LucideIcons.clock,
                          size: 12,
                          color: ComparisonColors.muted,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(note, style: ComparisonType.caption),
                      ),
                    ],
                  ),
          ),
        Wrap(
          spacing: 12,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${s.comparisonLegendShotA} · ${s.comparisonGraphSamples(data.a.samples.length)}',
              style: ComparisonType.caption.copyWith(fontSize: 10.5),
            ),
            Text(
              '${s.comparisonLegendShotB} · ${s.comparisonGraphSamples(data.b.samples.length)}',
              style: ComparisonType.caption.copyWith(fontSize: 10.5),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          s.comparisonGraphNoInterpolation,
          style: ComparisonType.caption.copyWith(
            fontSize: 10.5,
            color: ComparisonColors.muted,
          ),
        ),
      ],
    );
  }
}

class _InspectReadout extends StatelessWidget {
  const _InspectReadout({
    required this.data,
    required this.mode,
    required this.showA,
    required this.showB,
    required this.inspectTime,
    this.onClear,
  });

  final ComparisonGraphData data;
  final ComparisonGraphMode mode;
  final bool showA;
  final bool showB;
  final double? inspectTime;
  final VoidCallback? onClear;

  String _formatSample(ComparisonGraphSample? sample) {
    if (sample == null) return '—';
    final parts = <String>[];
    if (mode != ComparisonGraphMode.flow) {
      parts.add('${sample.weight.toStringAsFixed(1)} g');
    }
    if (mode != ComparisonGraphMode.weight) {
      final flow = sample.flow;
      parts.add(flow != null && flow.isFinite
          ? '${flow.toStringAsFixed(2)} g/s'
          : '—');
    }
    if (sample.pressure != null && sample.pressure!.isFinite) {
      parts.add('${sample.pressure!.toStringAsFixed(1)} bar');
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    if (inspectTime == null) {
      return Text(
        s.comparisonInspectHint,
        key: const ValueKey('comparison-inspect-hint'),
        style: ComparisonType.caption.copyWith(
          fontSize: 10.5,
          color: ComparisonColors.muted,
        ),
      );
    }

    final sampleA =
        showA ? OverlayGraphPainter.nearestSample(data.a, inspectTime!) : null;
    final sampleB =
        showB ? OverlayGraphPainter.nearestSample(data.b, inspectTime!) : null;

    return Container(
      key: const ValueKey('comparison-inspect-readout'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: ComparisonColors.panel2,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ComparisonColors.inputLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  s.comparisonInspectTime(inspectTime!),
                  style: ComparisonType.number.copyWith(
                    fontSize: 11,
                    color: ComparisonColors.text,
                  ),
                ),
                if (showA)
                  Text(
                    'A: ${_formatSample(sampleA)}',
                    key: const ValueKey('comparison-inspect-a'),
                    style: ComparisonType.caption.copyWith(
                      fontSize: 11,
                      color: ComparisonColors.amber,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                if (showB)
                  Text(
                    'B: ${_formatSample(sampleB)}',
                    key: const ValueKey('comparison-inspect-b'),
                    style: ComparisonType.caption.copyWith(
                      fontSize: 11,
                      color: ComparisonColors.blue,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
          if (onClear != null)
            GestureDetector(
              onTap: onClear,
              child: const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Icon(
                  LucideIcons.x,
                  size: 14,
                  color: ComparisonColors.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    super.key,
    required this.color,
    required this.label,
    required this.active,
    this.onTap,
  });

  final Color color;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: EdgeInsets.symmetric(
        horizontal: onTap == null ? 0 : 9,
        vertical: onTap == null ? 0 : 4,
      ),
      decoration: onTap == null
          ? null
          : BoxDecoration(
              color: active
                  ? color.withValues(alpha: 0.12)
                  : ComparisonColors.panel2,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: active
                    ? color.withValues(alpha: 0.45)
                    : ComparisonColors.controlBorder,
              ),
            ),
      child: Opacity(
        opacity: active ? 1 : 0.45,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: active ? color : ComparisonColors.muted,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: ComparisonType.caption.copyWith(
                color: active ? ComparisonColors.soft : ComparisonColors.muted,
                fontSize: 11.5,
                decoration: active ? null : TextDecoration.lineThrough,
              ),
            ),
          ],
        ),
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: content,
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? ComparisonColors.pillActiveBg
                : ComparisonColors.controlBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active
                  ? ComparisonColors.pillActiveBorder
                  : ComparisonColors.controlBorder,
            ),
          ),
          child: Text(
            label,
            style: ComparisonType.caption.copyWith(
              color: active ? ComparisonColors.text : ComparisonColors.soft,
              fontSize: 11.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _GraphWarning extends StatelessWidget {
  const _GraphWarning({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: ComparisonColors.tagBg.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: ComparisonColors.pillActiveBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              LucideIcons.triangleAlert,
              size: 13,
              color: ComparisonColors.amber,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: ComparisonType.caption.copyWith(
                color: ComparisonColors.tagText,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Paints the aligned overlay graph. Raw sample lists are read-only; nothing
/// is interpolated between saved samples.
class OverlayGraphPainter extends CustomPainter {
  const OverlayGraphPainter({
    required this.data,
    required this.mode,
    required this.labels,
    this.showA = true,
    this.showB = true,
    this.inspectTime,
  });

  static const double leftGutter = 38.0;
  static const double rightGutter = 42.0;

  final ComparisonGraphData data;
  final ComparisonGraphMode mode;
  final OverlayGraphAxisLabels labels;
  final bool showA;
  final bool showB;
  final double? inspectTime;

  /// Returns the closest real recorded sample to [targetTime] within [series],
  /// or null if the series has no samples or the closest point is too far away.
  static ComparisonGraphSample? nearestSample(
    ComparisonGraphSeries series,
    double targetTime, {
    double maxDistanceSeconds = 1.5,
  }) {
    if (series.samples.isEmpty || !targetTime.isFinite) return null;
    ComparisonGraphSample? best;
    var bestDist = double.infinity;
    for (final s in series.samples) {
      final d = (s.time - targetTime).abs();
      if (d < bestDist) {
        bestDist = d;
        best = s;
      }
    }
    if (best == null || bestDist > maxDistanceSeconds) return null;
    return best;
  }

  bool get showWeight => mode != ComparisonGraphMode.flow;
  bool get showFlow => mode != ComparisonGraphMode.weight;
  bool get showPressure => data.hasPressure;

  ComparisonAxisScale get weightScale =>
      ComparisonAxisScale.fit(data.maxWeight);
  ComparisonAxisScale get flowScale => ComparisonAxisScale.fit(data.maxFlow);
  ComparisonAxisScale get timeScale =>
      ComparisonAxisScale.fit(data.maxTime);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 120 || size.height < 120) return;

    const topGutter = 24.0;
    const bottomGutter = 36.0;

    final plotWidth = size.width - leftGutter - rightGutter;
    final plotHeight = size.height - topGutter - bottomGutter;
    if (plotWidth <= 10 || plotHeight <= 20) return;

    final hasPressurePlot = showPressure && plotHeight >= 130;
    final Rect mainPlot;
    final Rect? pressurePlot;
    if (hasPressurePlot) {
      final usable = plotHeight - 24;
      final mainHeight = usable * 0.64;
      mainPlot = Rect.fromLTWH(
        leftGutter,
        topGutter,
        plotWidth,
        mainHeight,
      );
      pressurePlot = Rect.fromLTWH(
        leftGutter,
        mainPlot.bottom + 24,
        plotWidth,
        usable - mainHeight,
      );
    } else {
      mainPlot = Rect.fromLTWH(
        leftGutter,
        topGutter,
        plotWidth,
        plotHeight,
      );
      pressurePlot = null;
    }

    final wScale = weightScale;
    final fScale = flowScale;
    final tScale = timeScale;
    final xMax = tScale.max;

    _drawAxisTitles(canvas, size, mainPlot, labels);
    _drawGridAndAxes(
      canvas,
      mainPlot,
      wScale: wScale,
      fScale: fScale,
      showWeight: showWeight,
      showFlow: showFlow,
    );
    _drawTimeAxis(canvas, mainPlot, tScale, labels, size);

    // Clip curves to the plotting area so nothing can spill into labels.
    canvas.save();
    canvas.clipRect(mainPlot);
    if (data.hasFirstDripMarker) {
      _drawFirstDripMarker(canvas, mainPlot);
    }
    if (showA) {
      _drawSeries(
        canvas,
        mainPlot,
        data.a,
        ComparisonColors.amber,
        xMax: xMax,
        weightScale: wScale,
        flowScale: fScale,
        showWeight: showWeight,
        showFlow: showFlow,
        dashedFlow: showWeight && showFlow,
      );
    }
    if (showB) {
      _drawSeries(
        canvas,
        mainPlot,
        data.b,
        ComparisonColors.blue,
        xMax: xMax,
        weightScale: wScale,
        flowScale: fScale,
        showWeight: showWeight,
        showFlow: showFlow,
        dashedFlow: showWeight && showFlow,
      );
    }
    if (inspectTime != null) {
      _drawInspectCrosshair(
        canvas,
        mainPlot,
        inspectTime!,
        xMax: xMax,
        weightScale: wScale,
        flowScale: fScale,
      );
    }
    canvas.restore();

    if (data.hasFirstDripMarker) {
      _drawFirstDripLabel(canvas, mainPlot, labels);
    }

    if (pressurePlot != null) {
      _drawPressurePlot(canvas, pressurePlot, size, labels);
    }
  }

  void _drawAxisTitles(
    Canvas canvas,
    Size size,
    Rect plot,
    OverlayGraphAxisLabels labels,
  ) {
    if (showWeight) {
      _paintText(
        canvas,
        labels.weight,
        Offset(plot.left, 4),
        const TextStyle(
          fontFamily: 'Inter',
          fontFamilyFallback: ['NotoSansThai'],
          color: ComparisonColors.chartText,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      );
    }
    if (showFlow) {
      final tp = _layoutText(
        labels.flow,
        const TextStyle(
          fontFamily: 'Inter',
          fontFamilyFallback: ['NotoSansThai'],
          color: ComparisonColors.chartText,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      );
      tp.paint(canvas, Offset(plot.right - tp.width, 4));
    }
  }

  void _drawGridAndAxes(
    Canvas canvas,
    Rect plot, {
    required ComparisonAxisScale wScale,
    required ComparisonAxisScale fScale,
    required bool showWeight,
    required bool showFlow,
  }) {
    final gridPaint = Paint()
      ..color = ComparisonColors.chartGrid
      ..strokeWidth = 0.8;
    final tickStyle = const TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: ['NotoSansThai'],
      color: ComparisonColors.chartText,
      fontSize: 8.5,
      fontWeight: FontWeight.w500,
      fontFeatures: [FontFeature.tabularFigures()],
    );

    final divisions = math.max(wScale.divisions, fScale.divisions);
    for (var i = 0; i <= divisions; i++) {
      final fraction = i / divisions;
      final y = plot.bottom - fraction * plot.height;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);

      if (showWeight) {
        final value = wScale.max * fraction;
        final tp = _layoutText(wScale.formatTick(value), tickStyle);
        tp.paint(canvas, Offset(plot.left - 6 - tp.width, y - tp.height / 2));
      }
      if (showFlow) {
        final value = fScale.max * fraction;
        final tp = _layoutText(fScale.formatTick(value), tickStyle);
        tp.paint(canvas, Offset(plot.right + 6, y - tp.height / 2));
      }
    }
    for (var i = 1; i <= wScale.divisions; i++) {
      final x = plot.left + (i / wScale.divisions) * plot.width;
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        gridPaint..color = ComparisonColors.chartGrid.withValues(alpha: 0.35),
      );
    }
  }

  void _drawTimeAxis(
    Canvas canvas,
    Rect plot,
    ComparisonAxisScale timeScale,
    OverlayGraphAxisLabels labels,
    Size size,
  ) {
    final tickStyle = const TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: ['NotoSansThai'],
      color: ComparisonColors.chartText,
      fontSize: 8.5,
      fontWeight: FontWeight.w500,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    final gridPaint = Paint()
      ..color = ComparisonColors.chartGrid.withValues(alpha: 0.35)
      ..strokeWidth = 0.8;
    final divisions = timeScale.divisions;
    for (var i = 0; i <= divisions; i++) {
      final fraction = i / divisions;
      final x = plot.left + fraction * plot.width;
      if (i > 0) {
        canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), gridPaint);
      }
      final tp = _layoutText(timeScale.formatTick(timeScale.max * fraction), tickStyle);
      final clampedX = (x - tp.width / 2)
          .clamp(0.0, math.max(0.0, size.width - tp.width))
          .toDouble();
      tp.paint(canvas, Offset(clampedX, plot.bottom + 4));
    }
    final titleStyle = const TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: ['NotoSansThai'],
      color: ComparisonColors.chartText,
      fontSize: 8.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    );
    final title = _layoutText(labels.time, titleStyle);
    title.paint(
      canvas,
      Offset(
        math.max(plot.left, plot.right - title.width),
        size.height - title.height - 4,
      ),
    );
  }

  void _drawInspectCrosshair(
    Canvas canvas,
    Rect plot,
    double time, {
    required double xMax,
    required ComparisonAxisScale weightScale,
    required ComparisonAxisScale flowScale,
  }) {
    final x = (plot.left + (time / xMax) * plot.width)
        .clamp(plot.left, plot.right)
        .toDouble();
    final linePaint = Paint()
      ..color = ComparisonColors.text.withValues(alpha: 0.45)
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), linePaint);

    void drawDot(ComparisonGraphSeries series, Color color) {
      final sample = nearestSample(series, time);
      if (sample == null) return;
      final sx = plot.left + (sample.time / xMax) * plot.width;
      if (showWeight) {
        final sy = plot.bottom - (sample.weight / weightScale.max) * plot.height;
        canvas.drawCircle(Offset(sx, sy), 3.6, Paint()..color = color);
        canvas.drawCircle(
          Offset(sx, sy),
          1.8,
          Paint()..color = ComparisonColors.chartBg,
        );
      }
      if (showFlow && sample.flow != null && sample.flow!.isFinite) {
        final sy = plot.bottom - (sample.flow! / flowScale.max) * plot.height;
        canvas.drawCircle(Offset(sx, sy), 3.2, Paint()..color = color);
      }
    }

    if (showA) drawDot(data.a, ComparisonColors.amber);
    if (showB) drawDot(data.b, ComparisonColors.blue);
  }

  void _drawFirstDripMarker(Canvas canvas, Rect plot) {
    final paint = Paint()
      ..color = ComparisonColors.marker.withValues(alpha: 0.75)
      ..strokeWidth = 1;
    const dash = 4.0;
    const gap = 3.0;
    var y = plot.top;
    while (y < plot.bottom) {
      final end = math.min(y + dash, plot.bottom);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.left, end), paint);
      y = end + gap;
    }
  }

  void _drawFirstDripLabel(
    Canvas canvas,
    Rect plot,
    OverlayGraphAxisLabels labels,
  ) {
    final style = const TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: ['NotoSansThai'],
      color: ComparisonColors.markerText,
      fontSize: 8,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.7,
    );
    final tp = _layoutText(labels.firstDrip, style);
    final origin = Offset(plot.left + 4, plot.top + 4);
    final bg = Paint()..color = ComparisonColors.chartBg.withValues(alpha: 0.82);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(origin.dx - 3, origin.dy - 2, tp.width + 6, tp.height + 4),
        const Radius.circular(3),
      ),
      bg,
    );
    tp.paint(canvas, origin);
  }

  void _drawSeries(
    Canvas canvas,
    Rect plot,
    ComparisonGraphSeries series,
    Color color, {
    required double xMax,
    required ComparisonAxisScale weightScale,
    required ComparisonAxisScale flowScale,
    required bool showWeight,
    required bool showFlow,
    required bool dashedFlow,
  }) {
    final samples = series.samples;
    if (samples.isEmpty) return;
    double xFor(double t) => plot.left + (t / xMax) * plot.width;
    double yWeight(double w) =>
        plot.bottom - (w / weightScale.max) * plot.height;
    double yFlow(double f) =>
        plot.bottom - (f / flowScale.max) * plot.height;

    if (showWeight) {
      final path = Path();
      for (var i = 0; i < samples.length; i++) {
        final s = samples[i];
        final x = xFor(s.time);
        final y = yWeight(s.weight);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (samples.length == 1) {
        canvas.drawCircle(
          Offset(xFor(samples.first.time), yWeight(samples.first.weight)),
          2.4,
          Paint()..color = color,
        );
      } else {
        canvas.drawPath(path, paint);
      }
    }

    if (showFlow) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = showWeight ? 1.6 : 2.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      Path? segment;
      Offset? lastPoint;
      var segmentPoints = 0;
      void flush() {
        if (segment == null) return;
        if (segmentPoints == 1 && lastPoint != null) {
          canvas.drawCircle(lastPoint!, 2.2, Paint()..color = color);
        } else if (dashedFlow) {
          _drawDashedPath(canvas, segment!, paint, 5, 3);
        } else {
          canvas.drawPath(segment!, paint);
        }
        segment = null;
        lastPoint = null;
        segmentPoints = 0;
      }

      for (final s in samples) {
        final f = s.flow;
        if (f == null || !f.isFinite) {
          flush();
          continue;
        }
        final point = Offset(xFor(s.time), yFlow(f));
        if (segment == null) {
          segment = Path()..moveTo(point.dx, point.dy);
        } else {
          segment!.lineTo(point.dx, point.dy);
        }
        lastPoint = point;
        segmentPoints++;
      }
      flush();
    }
  }

  void _drawPressurePlot(
    Canvas canvas,
    Rect plot,
    Size size,
    OverlayGraphAxisLabels labels,
  ) {
    final scale = ComparisonAxisScale.fit(data.maxPressure, divisions: 2);
    final gridPaint = Paint()
      ..color = ComparisonColors.chartGrid.withValues(alpha: 0.55)
      ..strokeWidth = 0.8;
    final tickStyle = const TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: ['NotoSansThai'],
      color: ComparisonColors.chartText,
      fontSize: 8.5,
      fontWeight: FontWeight.w500,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    final titleStyle = const TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: ['NotoSansThai'],
      color: ComparisonColors.chartText,
      fontSize: 9,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
    );
    _paintText(
      canvas,
      labels.pressure,
      Offset(plot.left, plot.top - 15),
      titleStyle,
    );

    for (var i = 0; i <= scale.divisions; i++) {
      final fraction = i / scale.divisions;
      final y = plot.bottom - fraction * plot.height;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      final tp = _layoutText(
        scale.formatTick(scale.max * fraction),
        tickStyle,
      );
      tp.paint(canvas, Offset(plot.right + 6, y - tp.height / 2));
    }

    final xMax = timeScale.max;
    double xFor(double t) => plot.left + (t / xMax) * plot.width;
    double yFor(double bar) =>
        plot.bottom - (bar / scale.max) * plot.height;

    canvas.save();
    canvas.clipRect(plot);
    void drawPressure(ComparisonGraphSeries series, Color color, bool dashed) {
      Path? segment;
      for (final s in series.samples) {
        final p = s.pressure;
        if (p == null || !p.isFinite) {
          if (segment != null) {
            _strokePressure(canvas, segment, color, dashed);
            segment = null;
          }
          continue;
        }
        final point = Offset(xFor(s.time), yFor(p));
        if (segment == null) {
          segment = Path()..moveTo(point.dx, point.dy);
        } else {
          segment.lineTo(point.dx, point.dy);
        }
      }
      if (segment != null) {
        _strokePressure(canvas, segment, color, dashed);
      }
    }

    if (showA) drawPressure(data.a, ComparisonColors.green, false);
    if (showB) drawPressure(data.b, ComparisonColors.green, true);
    canvas.restore();
  }

  void _strokePressure(Canvas canvas, Path path, Color color, bool dashed) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (dashed) {
      _drawDashedPath(canvas, path, paint, 4, 3);
    } else {
      canvas.drawPath(path, paint);
    }
  }

  void _drawDashedPath(
    Canvas canvas,
    Path path,
    Paint paint,
    double dash,
    double gap,
  ) {
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  TextPainter _layoutText(String text, TextStyle style) {
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
  }

  void _paintText(Canvas canvas, String text, Offset offset, TextStyle style) {
    _layoutText(text, style).paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant OverlayGraphPainter oldDelegate) {
    return oldDelegate.mode != mode ||
        oldDelegate.data != data ||
        oldDelegate.showA != showA ||
        oldDelegate.showB != showB ||
        oldDelegate.inspectTime != inspectTime ||
        oldDelegate.labels.weight != labels.weight ||
        oldDelegate.labels.flow != labels.flow ||
        oldDelegate.labels.pressure != labels.pressure ||
        oldDelegate.labels.time != labels.time ||
        oldDelegate.labels.firstDrip != labels.firstDrip;
  }
}
