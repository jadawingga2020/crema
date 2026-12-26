import '../models/shot.dart';

/// User's preferred shot in a comparison.
enum ComparisonChoice { a, b }

/// Metric rows shown in the V23 Shot Comparison table.
enum ComparisonMetricKind {
  dose,
  yield,
  ratio,
  preInfusion,
  totalTime,
  extractionTime,
  averageFlow,
}

/// One metric's raw value on both shots and their difference (B - A).
///
/// The raw difference is kept unrounded. Formatting rounds only at display
/// time so the numbers on screen never drift from the saved shot fields.
class ComparisonMetric {
  const ComparisonMetric({
    required this.kind,
    required this.a,
    required this.b,
    required this.difference,
  });

  final ComparisonMetricKind kind;
  final double? a;
  final double? b;
  final double? difference;
}

/// Metrics for a pair of saved shots using CREMA's existing definitions:
/// - Dose / Yield come from the saved shot fields.
/// - Brew ratio is Yield / Dose (same as Result screen).
/// - Total Time and Extraction Time are both T2 - T1 (the shot duration),
///   matching BrewController and ResultScreen.
/// - Pre-infusion is the recorded T1 - T0 duration.
/// - Average Flow is the saved shot.avgFlow value.
///
/// Missing or non-finite values stay null so the UI can show `—` instead of
/// inventing data. A difference is only available when both sides exist.
class ShotComparisonMetrics {
  const ShotComparisonMetrics({
    required this.dose,
    required this.yieldGrams,
    required this.ratio,
    required this.preInfusion,
    required this.totalTime,
    required this.extractionTime,
    required this.averageFlow,
  });

  final ComparisonMetric dose;
  final ComparisonMetric yieldGrams;
  final ComparisonMetric ratio;
  final ComparisonMetric preInfusion;
  final ComparisonMetric totalTime;
  final ComparisonMetric extractionTime;
  final ComparisonMetric averageFlow;

  List<ComparisonMetric> get rows => [
        dose,
        yieldGrams,
        ratio,
        preInfusion,
        totalTime,
        extractionTime,
        averageFlow,
      ];

  factory ShotComparisonMetrics.fromShots(Shot a, Shot b) {
    final valuesA = _ShotMetricValues.fromShot(a);
    final valuesB = _ShotMetricValues.fromShot(b);

    ComparisonMetric row(
      ComparisonMetricKind kind,
      double? left,
      double? right,
    ) {
      final difference = left == null || right == null ? null : right - left;
      return ComparisonMetric(
        kind: kind,
        a: left,
        b: right,
        difference: difference,
      );
    }

    return ShotComparisonMetrics(
      dose: row(
        ComparisonMetricKind.dose,
        valuesA.dose,
        valuesB.dose,
      ),
      yieldGrams: row(
        ComparisonMetricKind.yield,
        valuesA.yieldGrams,
        valuesB.yieldGrams,
      ),
      ratio: row(
        ComparisonMetricKind.ratio,
        valuesA.ratio,
        valuesB.ratio,
      ),
      preInfusion: row(
        ComparisonMetricKind.preInfusion,
        valuesA.preInfusion,
        valuesB.preInfusion,
      ),
      totalTime: row(
        ComparisonMetricKind.totalTime,
        valuesA.totalTime,
        valuesB.totalTime,
      ),
      extractionTime: row(
        ComparisonMetricKind.extractionTime,
        valuesA.extractionTime,
        valuesB.extractionTime,
      ),
      averageFlow: row(
        ComparisonMetricKind.averageFlow,
        valuesA.averageFlow,
        valuesB.averageFlow,
      ),
    );
  }
}

class _ShotMetricValues {
  const _ShotMetricValues({
    required this.dose,
    required this.yieldGrams,
    required this.ratio,
    required this.preInfusion,
    required this.totalTime,
    required this.extractionTime,
    required this.averageFlow,
  });

  final double? dose;
  final double? yieldGrams;
  final double? ratio;
  final double? preInfusion;
  final double? totalTime;
  final double? extractionTime;
  final double? averageFlow;

  factory _ShotMetricValues.fromShot(Shot shot) {
    final dose = _recorded(shot.dose);
    final yieldGrams = _recorded(shot.yieldGrams);
    final ratio = dose != null && yieldGrams != null
        ? yieldGrams / dose
        : null;
    final preInfusion = _recorded(shot.preInfusionSeconds);
    final duration = _recorded(shot.totalDuration);
    return _ShotMetricValues(
      dose: dose,
      yieldGrams: yieldGrams,
      ratio: ratio,
      preInfusion: preInfusion,
      totalTime: duration,
      extractionTime: duration,
      averageFlow: _recorded(shot.avgFlow),
    );
  }
}

/// Resolves a valid comparison pair from the saved shots. Shot A and Shot B
/// are always two different shots when at least two exist; stale or duplicate
/// ids are replaced deterministically using history order.
({Shot? a, Shot? b}) resolveComparisonPair(
  List<Shot> shots, {
  String? aId,
  String? bId,
}) {
  if (shots.isEmpty) return (a: null, b: null);
  Shot? byId(String? id) {
    if (id == null) return null;
    for (final shot in shots) {
      if (shot.id == id) return shot;
    }
    return null;
  }

  final a = byId(aId) ?? shots.first;
  if (shots.length < 2) return (a: a, b: null);
  var b = byId(bId);
  if (b == null || b.id == a.id) {
    b = shots.firstWhere((shot) => shot.id != a.id);
  }
  return (a: a, b: b);
}

double? _recorded(double value) {
  if (!value.isFinite || value <= 0) return null;
  return value;
}

/// Display value for a comparison metric, rounded only here for presentation.
String formatComparisonValue(ComparisonMetricKind kind, double? value) {
  if (value == null || !value.isFinite) return '—';
  switch (kind) {
    case ComparisonMetricKind.dose:
    case ComparisonMetricKind.yield:
      return '${value.toStringAsFixed(1)} g';
    case ComparisonMetricKind.ratio:
      return '1:${value.toStringAsFixed(2)}';
    case ComparisonMetricKind.preInfusion:
    case ComparisonMetricKind.totalTime:
    case ComparisonMetricKind.extractionTime:
      return '${value.toStringAsFixed(1)} s';
    case ComparisonMetricKind.averageFlow:
      return '${value.toStringAsFixed(2)} g/s';
  }
}

/// Display value for Difference = Shot B - Shot A with an explicit + / −.
String formatComparisonDifference(ComparisonMetricKind kind, double? value) {
  if (value == null || !value.isFinite) return '—';
  final decimals = kind == ComparisonMetricKind.ratio ||
          kind == ComparisonMetricKind.averageFlow
      ? 2
      : 1;
  final absolute = value.abs().toStringAsFixed(decimals);
  final sign = value == 0 ? '' : (value > 0 ? '+' : '−');
  final unit = switch (kind) {
    ComparisonMetricKind.dose ||
    ComparisonMetricKind.yield =>
      ' g',
    ComparisonMetricKind.preInfusion ||
    ComparisonMetricKind.totalTime ||
    ComparisonMetricKind.extractionTime =>
      ' s',
    ComparisonMetricKind.averageFlow => ' g/s',
    ComparisonMetricKind.ratio => '',
  };
  return '$sign$absolute$unit';
}
