import 'dart:math' as math;

import '../models/shot.dart';
import 'flow_rate_calculator.dart';

/// How an overlay series was placed on the shared comparison time axis.
enum ComparisonAlignment {
  /// Wall-clock sample timestamps were compared with the confirmed
  /// [Shot.firstDripAt] timestamp. This is the preferred alignment.
  firstDripTimestamp,

  /// No first-drip timestamp was stored, so the saved pre-infusion duration
  /// (`T1 - T0`) was subtracted from sample elapsed time. Clearly reported as
  /// a fallback.
  firstDripElapsedFallback,

  /// Neither first-drip timestamp nor pre-infusion duration exists. Samples
  /// stay on the shot-start timeline and the UI shows a warning.
  shotStartFallback,
}

/// Presentation sample on the aligned comparison timeline. Raw samples are
/// never modified; only the relative time and display flow are computed.
class ComparisonGraphSample {
  const ComparisonGraphSample({
    required this.time,
    required this.weight,
    required this.flow,
    required this.pressure,
  });

  /// Seconds on the shared comparison axis (0 = confirmed first drip when
  /// aligned, otherwise the documented shot-start fallback).
  final double time;
  final double weight;

  /// Derived flow in g/s, using the same calculator as Extraction Lab.
  final double? flow;

  /// Real pressure sensor reading in bar, or null when not measured.
  final double? pressure;
}

class ComparisonGraphSeries {
  const ComparisonGraphSeries({
    required this.samples,
    required this.alignment,
    required this.hasFirstDripMarker,
    required this.rawSampleCount,
  });

  final List<ComparisonGraphSample> samples;
  final ComparisonAlignment alignment;

  /// True only when a real confirmed first-drip timestamp was recorded.
  final bool hasFirstDripMarker;
  final int rawSampleCount;

  bool get isEmpty => samples.isEmpty;

  double get maxTime => samples.isEmpty
      ? 0
      : samples.fold<double>(0, (m, s) => math.max(m, s.time));

  double get maxWeight => samples.isEmpty
      ? 0
      : samples.fold<double>(0, (m, s) => math.max(m, s.weight));

  double get maxFlow => samples.fold<double>(0, (m, s) {
        final f = s.flow;
        return f == null || !f.isFinite ? m : math.max(m, f);
      });

  double get maxPressure => samples.fold<double>(0, (m, s) {
        final p = s.pressure;
        return p == null || !p.isFinite ? m : math.max(m, p);
      });

  bool get hasPressure => samples.any((s) => s.pressure != null);
}

/// Overlay graph data for two saved shots.
class ComparisonGraphData {
  const ComparisonGraphData({required this.a, required this.b});

  final ComparisonGraphSeries a;
  final ComparisonGraphSeries b;

  bool get isEmpty => a.isEmpty && b.isEmpty;
  bool get hasPressure => a.hasPressure || b.hasPressure;
  bool get hasFirstDripMarker =>
      a.hasFirstDripMarker || b.hasFirstDripMarker;
  bool get alignmentMixed => a.alignment != b.alignment;
  bool get anyFallback => a.alignment != ComparisonAlignment.firstDripTimestamp ||
      b.alignment != ComparisonAlignment.firstDripTimestamp;

  double get maxTime => math.max(a.maxTime, b.maxTime);
  double get maxWeight => math.max(a.maxWeight, b.maxWeight);
  double get maxFlow => math.max(a.maxFlow, b.maxFlow);
  double get maxPressure => math.max(a.maxPressure, b.maxPressure);

  /// Builds aligned presentation series from the saved shot data. Samples stay
  /// independent (different counts and timestamps are fine); no interpolation
  /// writes back to the shot or invents points.
  factory ComparisonGraphData.fromShots(
    Shot shotA,
    Shot shotB, {
    double flowWindowSeconds = FlowRateCalculator.defaultWindowSeconds,
  }) {
    return ComparisonGraphData(
      a: _seriesFor(shotA, flowWindowSeconds),
      b: _seriesFor(shotB, flowWindowSeconds),
    );
  }
}

ComparisonGraphSeries _seriesFor(Shot shot, double flowWindowSeconds) {
  final raw = shot.effectiveSeries;
  final alignment = _alignmentFor(shot);
  final hasMarker = alignment == ComparisonAlignment.firstDripTimestamp;
  if (raw.isEmpty) {
    return ComparisonGraphSeries(
      samples: const [],
      alignment: alignment,
      hasFirstDripMarker: hasMarker,
      rawSampleCount: 0,
    );
  }

  // Saved samples carry their measured flow values. Only missing flow values
  // are derived here with CREMA's existing calculator; the shot's stored data
  // is never mutated.
  final derivedFlows = FlowRateCalculator.forSeries(
    raw,
    FlowRateCalculator.normalizeWindow(flowWindowSeconds),
  );

  final computed = <ComparisonGraphSample>[];
  for (var i = 0; i < raw.length; i++) {
    final sample = raw[i];
    final double time;
    switch (alignment) {
      case ComparisonAlignment.firstDripTimestamp:
        time = sample.timestamp
                .difference(shot.firstDripAt!)
                .inMicroseconds /
            1000000.0;
        break;
      case ComparisonAlignment.firstDripElapsedFallback:
        time = sample.elapsed - shot.preInfusionSeconds;
        break;
      case ComparisonAlignment.shotStartFallback:
        time = sample.elapsed;
        break;
    }
    if (!time.isFinite) continue;
    // Extraction comparison starts at the confirmed first drip. Earlier
    // pre-infusion samples belong to the pre-infusion record, not to this
    // shared extraction axis.
    if (alignment != ComparisonAlignment.shotStartFallback &&
        time < -1e-6) {
      continue;
    }
    final safeTime = time.abs() < 1e-6 ? 0.0 : time;
    final rawFlow = sample.flowRate;
    final resolvedFlow = rawFlow != null &&
            rawFlow.isFinite
        ? rawFlow
        : (i < derivedFlows.length && derivedFlows[i].isFinite
            ? derivedFlows[i]
            : null);
    computed.add(
      ComparisonGraphSample(
        time: safeTime,
        weight: sample.weight.isFinite ? sample.weight : 0,
        flow: resolvedFlow,
        pressure: sample.pressure != null && sample.pressure!.isFinite
            ? sample.pressure
            : null,
      ),
    );
  }
  computed.sort((x, y) => x.time.compareTo(y.time));
  return ComparisonGraphSeries(
    samples: List.unmodifiable(computed),
    alignment: alignment,
    hasFirstDripMarker: hasMarker,
    rawSampleCount: raw.length,
  );
}

ComparisonAlignment _alignmentFor(Shot shot) {
  // Legacy curve samples get synthetic timestamps anchored to the shot date,
  // so wall-clock alignment is only valid when real timestamped samples were
  // saved together with the confirmed first-drip timestamp.
  if (shot.hasTimeSeries && shot.firstDripAt != null) {
    return ComparisonAlignment.firstDripTimestamp;
  }
  if (shot.preInfusionSeconds.isFinite && shot.preInfusionSeconds > 0) {
    return ComparisonAlignment.firstDripElapsedFallback;
  }
  return ComparisonAlignment.shotStartFallback;
}

/// Indices of samples that have a real pressure reading, used for tests and
/// painter bookkeeping without mutating the raw series.
List<int> pressureSampleIndices(ComparisonGraphSeries series) {
  final indices = <int>[];
  for (var i = 0; i < series.samples.length; i++) {
    if (series.samples[i].pressure != null) indices.add(i);
  }
  return indices;
}
