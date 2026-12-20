import 'dart:math' as math;

import '../models/shot.dart';
import '../models/time_series.dart';

/// Calculates flow rate (g/s) from a weight time-series using the slope of
/// weight over a trailing time window (dW/dt).
///
/// The least-squares slope over the selected window filters scale noise: a
/// longer window gives a calmer curve, a shorter window reacts faster. Values
/// are clamped to 0..12 g/s so a bumped cup can never launch the graph.
abstract class FlowRateCalculator {
  static const double maxFlow = 12.0;
  static const double minWindowSeconds = 0.5;
  static const double maxWindowSeconds = 3.0;
  static const double defaultWindowSeconds = 1.0;

  static double normalizeWindow(double seconds) {
    if (!seconds.isFinite) return defaultWindowSeconds;
    return seconds.clamp(minWindowSeconds, maxWindowSeconds).toDouble();
  }

  /// Computes flow at every timestamp. Index 0 is always 0 because a rate
  /// cannot be measured from a single point.
  static List<double> compute({
    required List<double> times,
    required List<double> weights,
    required double windowSeconds,
  }) {
    if (times.isEmpty) return const [];
    final window = normalizeWindow(windowSeconds);
    final count = math.min(times.length, weights.length);
    final out = List<double>.filled(count, 0);
    for (var i = 1; i < count; i++) {
      out[i] = _slopeAt(times, weights, i, window);
    }
    return out;
  }

  static double _slopeAt(
    List<double> times,
    List<double> weights,
    int endIndex,
    double window,
  ) {
    final endT = times[endIndex];
    if (!endT.isFinite) return 0;
    final windowStart = endT - window;
    var first = endIndex;
    while (first > 0 && times[first - 1] >= windowStart) {
      first--;
    }
    // If readings are sparse, compare against the previous real reading rather
    // than pretending flow is zero while coffee is clearly arriving.
    if (first == endIndex) first = endIndex - 1;
    final n = endIndex - first + 1;
    if (n < 2) return 0;

    var meanT = 0.0;
    var meanW = 0.0;
    for (var i = first; i <= endIndex; i++) {
      meanT += times[i];
      meanW += weights[i];
    }
    meanT /= n;
    meanW /= n;
    var covariance = 0.0;
    var variance = 0.0;
    for (var i = first; i <= endIndex; i++) {
      final dt = times[i] - meanT;
      covariance += dt * (weights[i] - meanW);
      variance += dt * dt;
    }
    if (variance <= 1e-12) return 0;
    final slope = covariance / variance;
    if (!slope.isFinite || slope <= 0) return 0;
    return slope.clamp(0.0, maxFlow).toDouble();
  }

  /// Flow values aligned with [samples], recalculated from weight and elapsed
  /// time using [windowSeconds]. Stored flow values on the samples are ignored
  /// so changing the window always recomputes the whole shot consistently.
  static List<double> forSeries(
    List<TimeSeriesSample> samples,
    double windowSeconds,
  ) {
    final times = <double>[];
    final weights = <double>[];
    for (final s in samples) {
      times.add(s.elapsed);
      weights.add(s.weight);
    }
    return compute(
      times: times,
      weights: weights,
      windowSeconds: windowSeconds,
    );
  }

  /// Flow values aligned with legacy [FlowSample] curve points.
  static List<double> forCurve(
    List<FlowSample> curve,
    double windowSeconds,
  ) {
    final times = <double>[];
    final weights = <double>[];
    for (final s in curve) {
      times.add(s.t);
      weights.add(s.weight);
    }
    return compute(
      times: times,
      weights: weights,
      windowSeconds: windowSeconds,
    );
  }

  /// Replaces each curve point's flow with a value derived from weight using
  /// the chosen window. Shape, timestamps and weights are preserved.
  static List<FlowSample> recomputeCurve(
    List<FlowSample> curve,
    double windowSeconds,
  ) {
    final flows = forCurve(curve, windowSeconds);
    return [
      for (var i = 0; i < curve.length; i++)
        FlowSample(t: curve[i].t, weight: curve[i].weight, flow: flows[i]),
    ];
  }

  /// Latest flow value for a list of samples. Returns 0 for empty or single
  /// point input.
  static double latest(List<TimeSeriesSample> samples, double windowSeconds) {
    final flows = forSeries(samples, windowSeconds);
    return flows.isEmpty ? 0 : flows.last;
  }
}
