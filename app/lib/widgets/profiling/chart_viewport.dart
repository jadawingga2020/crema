import 'dart:math' as math;

/// Full time range used by a chart: the shot duration plus a little right
/// padding, with a comfortable 10-second minimum for live graphs before the
/// shot has collected much data.
double chartTotalMax(double dataMax) {
  if (!dataMax.isFinite || dataMax <= 0) return 10.0;
  return math.max(10.0, dataMax * 1.05);
}

/// Visible time window of an extraction chart, in shot seconds.
///
/// Pure value type so zoom/pan clamping can be unit-tested without a widget.
class ChartViewport {
  const ChartViewport({required this.start, required this.end});

  factory ChartViewport.full(double totalMax) {
    return ChartViewport(start: 0, end: math.max(1e-3, totalMax));
  }

  final double start;
  final double end;

  double get span => math.max(1e-6, end - start);

  /// Time at a horizontal fraction (0 = plot left, 1 = plot right).
  double timeAtFraction(double fraction) {
    final f = fraction.isFinite ? fraction.clamp(0.0, 1.0) : 0.0;
    return start + span * f;
  }

  /// Zooms by [scale] (>1 zooms in) while keeping [focusTime] under the same
  /// relative position. The new span is clamped to [minSpan]..[totalMax] and
  /// the window is kept inside 0..[totalMax].
  ChartViewport zoomAt(
    double scale, {
    required double focusTime,
    required double totalMax,
    double minSpan = 2.0,
  }) {
    final maxSpan = math.max(totalMax, 1e-3);
    final minAllowed = math.min(minSpan, maxSpan);
    final safeScale = scale.isFinite ? scale.clamp(0.05, 20.0).toDouble() : 1.0;
    final newSpan = (span / safeScale).clamp(minAllowed, maxSpan).toDouble();
    final focus = focusTime.clamp(start, end).toDouble();
    final rel = ((focus - start) / span).clamp(0.0, 1.0).toDouble();
    final newStart = focus - rel * newSpan;
    return ChartViewport(start: newStart, end: newStart + newSpan)
        .clamped(maxSpan);
  }

  /// Shifts the window by [deltaSeconds]; positive moves later in the shot.
  ChartViewport panBy(double deltaSeconds, {required double totalMax}) {
    if (!deltaSeconds.isFinite) return this;
    return ChartViewport(
      start: start + deltaSeconds,
      end: end + deltaSeconds,
    ).clamped(totalMax);
  }

  /// Keeps the span and slides the window inside 0..[totalMax].
  ChartViewport clamped(double totalMax) {
    final maxSpan = math.max(totalMax, 1e-3);
    final currentSpan = span.clamp(1e-3, maxSpan).toDouble();
    var newStart = start;
    if (newStart + currentSpan > maxSpan) newStart = maxSpan - currentSpan;
    if (newStart < 0) newStart = 0;
    return ChartViewport(start: newStart, end: newStart + currentSpan);
  }

  @override
  bool operator ==(Object other) {
    return other is ChartViewport &&
        (other.start - start).abs() < 1e-9 &&
        (other.end - end).abs() < 1e-9;
  }

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() =>
      'ChartViewport(${start.toStringAsFixed(2)}..${end.toStringAsFixed(2)})';
}
