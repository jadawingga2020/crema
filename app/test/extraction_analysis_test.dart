import 'dart:convert';
import 'dart:math' as math;

import 'package:crema/analysis/extraction_analyzer.dart';
import 'package:crema/analysis/flow_rate_calculator.dart';
import 'package:crema/models/extraction_profile.dart';
import 'package:crema/models/shot.dart';
import 'package:crema/models/time_series.dart';
import 'package:flutter_test/flutter_test.dart';

TimeSeriesSample _sample(
  double t,
  double weight, {
  ExtractionState state = ExtractionState.preInfusion,
  DataSource source = DataSource.bleScale,
  double? pressure,
}) {
  return TimeSeriesSample(
    timestamp: DateTime(2026, 1, 1, 8).add(
      Duration(milliseconds: (t * 1000).round()),
    ),
    elapsed: t,
    weight: weight,
    pressure: pressure,
    state: state,
    source: source,
  );
}

/// Builds a weight series from a flow-rate function using 10 Hz samples.
List<TimeSeriesSample> _seriesFromFlow(
  double Function(double t) flow, {
  required double duration,
  double dt = 0.1,
  DataSource source = DataSource.bleScale,
  double? Function(double t)? pressure,
  double? stopAtWeight,
}) {
  final out = <TimeSeriesSample>[];
  var weight = 0.0;
  for (var i = 0; i * dt <= duration + 1e-9; i++) {
    final t = i * dt;
    out.add(_sample(
      t,
      weight,
      source: source,
      pressure: pressure?.call(t),
    ));
    if (stopAtWeight != null && weight >= stopAtWeight) break;
    final f = flow(t);
    weight += f * dt;
  }
  return out;
}

double _demoLikeFlow(double t) {
  if (t < 2.0) return 0;
  if (t < 3.0) return 1.0;
  if (t < 3.6) return 1.0 + (t - 3.0) / 0.6 * 1.0;
  if (t < 19.0) return 2.0;
  return 1.2;
}

ExtractionProfile _wideProfile() {
  return const ExtractionProfile(
    preInfusion: PhaseConfig(minSeconds: 0.25, maxSeconds: 20, target: 1.0),
    pressureBuildUp: PhaseConfig(minSeconds: 0.2, maxSeconds: 20, target: 1.7),
    mainExtraction: PhaseConfig(minSeconds: 1, maxSeconds: 120, target: 2.0),
    decliningFlow: PhaseConfig(minSeconds: 0.25, maxSeconds: 40, target: 1.65),
    complete: PhaseConfig(minSeconds: 1, maxSeconds: 240, target: 36.0),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FlowRateCalculator', () {
    test('recovers a linear 2 g/s ramp and keeps the first sample at zero', () {
      final times = [for (var i = 0; i <= 30; i++) i * 0.1];
      final weights = [for (final t in times) t * 2.0];
      final flows = FlowRateCalculator.compute(
        times: times,
        weights: weights,
        windowSeconds: 1.0,
      );
      expect(flows.first, 0);
      for (var i = 10; i < flows.length; i++) {
        expect(flows[i], closeTo(2.0, 0.001));
      }
    });

    test('negative weight change clamps flow to zero and spikes to 12', () {
      final times = [0.0, 0.2, 0.4, 0.6];
      final weights = [10.0, 9.5, 20.0, 20.0];
      final flows = FlowRateCalculator.compute(
        times: times,
        weights: weights,
        windowSeconds: 0.5,
      );
      expect(flows[1], 0);
      expect(flows[2], FlowRateCalculator.maxFlow);
      expect(flows.every((f) => f >= 0 && f <= 12), isTrue);
    });

    test('a longer window filters scale noise', () {
      final rnd = math.Random(7);
      final times = [for (var i = 0; i <= 100; i++) i * 0.1];
      final weights = [
        for (final t in times) 2.0 * t + (rnd.nextDouble() - 0.5) * 0.5,
      ];
      double spread(double window) {
        final flows = FlowRateCalculator.compute(
          times: times,
          weights: weights,
          windowSeconds: window,
        ).sublist(10);
        final mean = flows.reduce((a, b) => a + b) / flows.length;
        return flows.map((f) => (f - mean).abs()).reduce(math.max);
      }

      expect(spread(2.5), lessThan(spread(0.5)));
    });

    test('window is clamped to 0.5..3.0 seconds', () {
      expect(FlowRateCalculator.normalizeWindow(0), 0.5);
      expect(FlowRateCalculator.normalizeWindow(10), 3.0);
      expect(FlowRateCalculator.normalizeWindow(1.25), 1.25);
      expect(FlowRateCalculator.normalizeWindow(double.nan), 1.0);
    });
  });

  group('ExtractionProfile', () {
    test('defaults round-trip through JSON and keep five phases', () {
      final json = ExtractionProfile.defaults.toJsonString();
      final restored = ExtractionProfile.fromJsonString(json);
      expect(restored.preInfusion.target, 1.0);
      expect(restored.pressureBuildUp.target, 1.7);
      expect(restored.mainExtraction.target, 2.0);
      expect(restored.decliningFlow.target, 1.65);
      expect(restored.complete.target, 36.0);
      expect(restored.mainExtraction.maxSeconds, 22.0);
    });

    test('sanitizing orders windows and keeps decline below build-up flow', () {
      final bad = ExtractionProfile.defaults.copyWith(
        decliningFlow: const PhaseConfig(
          minSeconds: 2,
          maxSeconds: 1,
          target: 2.4,
        ),
      );
      final safe = bad.sanitized();
      expect(safe.decliningFlow.minSeconds, lessThanOrEqualTo(safe.decliningFlow.maxSeconds));
      expect(safe.decliningFlow.minSeconds, 1);
      expect(safe.decliningFlow.maxSeconds, 2);
      expect(safe.pressureBuildUp.target, greaterThan(safe.decliningFlow.target));
    });

    test('malformed JSON falls back to defaults', () {
      expect(
        ExtractionProfile.fromJsonString('not json').mainExtraction.target,
        2.0,
      );
      final partial = ExtractionProfile.fromJson({'preInfusion': {'min': 2}});
      expect(partial.preInfusion.minSeconds, 2);
      expect(partial.mainExtraction.target, 2.0);
    });
  });

  group('Time-series model', () {
    test('JSON round-trip keeps timestamp, pressure, state and source', () {
      final s = TimeSeriesSample(
        timestamp: DateTime.utc(2026, 3, 4, 5, 6, 7, 890),
        elapsed: 12.345,
        weight: 18.21,
        flowRate: 2.14,
        pressure: 8.6,
        state: ExtractionState.mainExtraction,
        source: DataSource.bleScale,
      );
      final restored = TimeSeriesSample.fromJson(
        Map<String, dynamic>.from(jsonDecode(jsonEncode(s.toJson())) as Map),
      );
      expect(restored.timestamp, s.timestamp);
      expect(restored.elapsed, closeTo(12.345, 0.001));
      expect(restored.weight, 18.21);
      expect(restored.flowRate, closeTo(2.14, 0.01));
      expect(restored.pressure, 8.6);
      expect(restored.state, ExtractionState.mainExtraction);
      expect(restored.source, DataSource.bleScale);
    });

    test('null pressure stays null through JSON', () {
      final s = TimeSeriesSample(
        timestamp: DateTime.utc(2026),
        elapsed: 1,
        weight: 2,
        source: DataSource.demoScale,
      );
      final restored = TimeSeriesSample.fromJson(s.toJson());
      expect(restored.pressure, isNull);
      expect(restored.flowRate, isNull);
      expect(restored.source, DataSource.demoScale);
    });

    test('simplifyTimeSeries keeps first, last and the point budget', () {
      final input = [
        for (var i = 0; i < 500; i++) _sample(i * 0.1, i * 0.2),
      ];
      final out = simplifyTimeSeries(input, maxPoints: 50);
      expect(out.length, lessThanOrEqualTo(50));
      expect(out.first.elapsed, input.first.elapsed);
      expect(out.last.elapsed, input.last.elapsed);
      expect(out.map((s) => s.elapsed).toList(), orderedEquals(
        [...out.map((s) => s.elapsed)]..sort(),
      ));
    });

    test('legacy Shot JSON without timeSeries maps its curve without inventing pressure', () {
      final legacy = jsonDecode(jsonEncode({
        'id': 'old',
        'date': '2025-05-01T08:00:00.000',
        'dose': 18.0,
        'yield': 36.0,
        'duration': 27.0,
        'ratio': 2.0,
        'avgFlow': 1.33,
        'peakFlow': 2.4,
        'firstDrop': 2.5,
        'preinfusion': 2.5,
        'diagnosis': 'balanced',
        'target': 36.0,
        'curve': [
          [0.0, 0.0, 0.0],
          [1.0, 0.4, 0.5],
          [27.0, 36.0, 1.8],
        ],
        'demo': true,
      })) as Map<String, dynamic>;
      final shot = Shot.fromJson(legacy);
      expect(shot.hasTimeSeries, isFalse);
      final series = shot.effectiveSeries;
      expect(series.length, 3);
      expect(series[1].elapsed, 1.0);
      expect(series[1].weight, 0.4);
      expect(series.every((s) => s.pressure == null), isTrue);
      expect(series.every((s) => s.source == DataSource.demoScale), isTrue);
      expect(series[2].timestamp.difference(shot.date).inSeconds, 27);
    });

    test('new Shot round-trip keeps time-series and source separation', () {
      final base = Shot.fromJson(jsonDecode(jsonEncode({
        'id': 'new',
        'date': '2026-05-01T08:00:00.000',
        'dose': 18.0,
        'yield': 36.0,
        'duration': 27.0,
        'ratio': 2.0,
        'avgFlow': 1.33,
        'peakFlow': 2.4,
        'firstDrop': 2.5,
        'preinfusion': 2.5,
        'diagnosis': 'balanced',
        'target': 36.0,
        'curve': const [],
        'demo': false,
      })) as Map<String, dynamic>);
      final shot = Shot(
        id: base.id,
        date: base.date,
        dose: base.dose,
        yieldGrams: base.yieldGrams,
        duration: base.duration,
        ratio: base.ratio,
        avgFlow: base.avgFlow,
        peakFlow: base.peakFlow,
        firstDrop: base.firstDrop,
        preinfusion: base.preinfusion,
        diagnosis: base.diagnosis,
        target: base.target,
        timeSeries: [
          TimeSeriesSample(
            timestamp: DateTime.utc(2026, 5, 1, 8),
            elapsed: 0,
            weight: 0,
            flowRate: 0,
            state: ExtractionState.preInfusion,
            source: DataSource.bleScale,
          ),
        ],
      );
      final restored = Shot.fromJson(
        Map<String, dynamic>.from(jsonDecode(jsonEncode(shot.toJson())) as Map),
      );
      expect(restored.hasTimeSeries, isTrue);
      expect(restored.effectiveSeries.single.source, DataSource.bleScale);
      expect(restored.copyWith(note: 'hi').timeSeries, hasLength(1));
    });
  });

  group('ExtractionAnalyzer', () {
    test('confirms all five phases from measured weight and flow', () {
      final series = _seriesFromFlow(_demoLikeFlow, duration: 23);
      final analysis = ExtractionAnalyzer.analyze(
        series: series,
        profile: ExtractionProfile.defaults.copyWith(
          complete: PhaseConfig(
            minSeconds: 10,
            maxSeconds: 40,
            target: series.last.weight,
          ),
        ),
        flowWindowSeconds: 1.0,
        finished: true,
      );

      expect(analysis.finished, isTrue);
      expect(analysis.activePhase, ExtractionState.complete);
      for (final phase in [
        ExtractionState.preInfusion,
        ExtractionState.pressureBuildUp,
        ExtractionState.mainExtraction,
        ExtractionState.decliningFlow,
        ExtractionState.complete,
      ]) {
        final r = analysis.phaseResult(phase);
        expect(r.confirmed, isTrue, reason: '${phase.name} should be confirmed');
        expect(r.verdict, isNot(PhaseVerdict.unconfirmed));
      }
      expect(analysis.preInfusion.duration, closeTo(3.0, 0.3));
      expect(analysis.preInfusion.verdict, PhaseVerdict.onTarget);
      expect(analysis.pressureBuildUp.start, closeTo(analysis.preInfusion.end!, 0.001));
      expect(analysis.mainExtraction.start,
          closeTo(analysis.pressureBuildUp.end!, 0.001));
      expect(analysis.mainExtraction.duration!,
          greaterThan(analysis.decliningFlow.duration!));
      expect(analysis.decliningFlow.start!,
          greaterThan(analysis.mainExtraction.start!));
      expect(analysis.complete.duration, closeTo(series.last.elapsed, 0.001));
      expect(analysis.firstCoffeeTime, isNotNull);
      expect(analysis.peakFlow, greaterThan(1.8));
      expect(analysis.hasPressure, isFalse);
    });

    test('timers alone never confirm phases without measured evidence', () {
      // A finished 25 second shot where the scale never moved.
      final series = [
        for (var i = 0; i <= 250; i++) _sample(i * 0.1, 0.0),
      ];
      final analysis = ExtractionAnalyzer.analyze(
        series: series,
        profile: ExtractionProfile.defaults,
        finished: true,
      );
      for (final phase in [
        ExtractionState.preInfusion,
        ExtractionState.pressureBuildUp,
        ExtractionState.mainExtraction,
        ExtractionState.decliningFlow,
      ]) {
        final r = analysis.phaseResult(phase);
        expect(r.confirmed, isFalse, reason: phase.name);
        expect(r.verdict, PhaseVerdict.unconfirmed, reason: phase.name);
        expect(r.actualTarget, isNull, reason: phase.name);
      }
      expect(analysis.complete.confirmed, isTrue);
      expect(analysis.complete.verdict, PhaseVerdict.offTarget);
      expect(analysis.firstCoffeeTime, isNull);
    });

    test('a shot that never reaches the build-up flow leaves later phases unconfirmed', () {
      // 0.6 g/s for 25 s: weight still crosses 1 g but flow never reaches 1.7.
      final series = _seriesFromFlow((_) => 0.6, duration: 25);
      final profile = ExtractionProfile.defaults.copyWith(
        complete: const PhaseConfig(
          minSeconds: 10,
          maxSeconds: 40,
          target: 15.0,
        ),
      );
      final analysis = ExtractionAnalyzer.analyze(
        series: series,
        profile: profile,
        finished: true,
      );
      expect(analysis.preInfusion.confirmed, isTrue);
      expect(analysis.pressureBuildUp.confirmed, isFalse);
      expect(analysis.pressureBuildUp.verdict, PhaseVerdict.unconfirmed);
      expect(analysis.mainExtraction.confirmed, isFalse);
      expect(analysis.mainExtraction.verdict, PhaseVerdict.unconfirmed);
      expect(analysis.decliningFlow.confirmed, isFalse);
      expect(analysis.complete.confirmed, isTrue);
    });

    test('live processing marks phases in progress and never completes early', () {
      // Let the flow ramp reach build-up but not the main/decline phases.
      final series = _seriesFromFlow(_demoLikeFlow, duration: 3.75);
      final analysis = ExtractionAnalyzer.analyze(
        series: series,
        profile: _wideProfile(),
        finished: false,
      );
      expect(analysis.activePhase, ExtractionState.pressureBuildUp);
      expect(analysis.preInfusion.confirmed, isTrue);
      expect(analysis.preInfusion.inProgress, isFalse);
      expect(analysis.pressureBuildUp.confirmed, isTrue);
      expect(analysis.pressureBuildUp.inProgress, isTrue);
      expect(analysis.pressureBuildUp.verdict, PhaseVerdict.pending);
      expect(analysis.mainExtraction.confirmed, isFalse);
      expect(analysis.mainExtraction.verdict, PhaseVerdict.pending);
      expect(analysis.decliningFlow.confirmed, isFalse);
      expect(analysis.complete.confirmed, isFalse);
      expect(analysis.complete.verdict, PhaseVerdict.pending);
      final metrics = analysis.metrics(dose: 18);
      expect(metrics.preInfusionDuration, closeTo(3.0, 0.15));
      expect(metrics.brewingDuration, isNotNull);

      // Once the ramp crosses the build-up target, main extraction is live.
      final later = ExtractionAnalyzer.analyze(
        series: _seriesFromFlow(_demoLikeFlow, duration: 4.5),
        profile: _wideProfile(),
        finished: false,
      );
      expect(later.activePhase, ExtractionState.mainExtraction);
      expect(later.mainExtraction.confirmed, isTrue);
      expect(later.mainExtraction.inProgress, isTrue);
      expect(later.mainExtraction.verdict, PhaseVerdict.pending);
      expect(later.complete.verdict, PhaseVerdict.pending);
    });

    test('pressure is only reported when real readings exist', () {
      final without = _seriesFromFlow(_demoLikeFlow, duration: 23);
      final noPressure = ExtractionAnalyzer.analyze(
        series: without,
        profile: ExtractionProfile.defaults,
        finished: true,
      );
      expect(noPressure.averagePressure, isNull);
      expect(noPressure.metrics(dose: 18).pressure, isNull);

      final withPressure = _seriesFromFlow(
        _demoLikeFlow,
        duration: 23,
        pressure: (t) => t < 4 ? null : 9.0,
      );
      final analysis = ExtractionAnalyzer.analyze(
        series: withPressure,
        profile: ExtractionProfile.defaults,
        finished: true,
      );
      expect(analysis.averagePressure, closeTo(9.0, 0.001));
      expect(analysis.pressureSampleCount, greaterThan(0));
      expect(analysis.metrics(dose: 18).pressure, closeTo(9.0, 0.001));
    });

    test('flow window recomputes the curve, peak and metrics from weight', () {
      final rnd = math.Random(3);
      final times = [for (var i = 0; i <= 200; i++) i * 0.1];
      final weights = <double>[];
      var w = 0.0;
      for (var i = 0; i < times.length; i++) {
        final noise = (rnd.nextDouble() - 0.5) * 0.35;
        weights.add(math.max(0, w + noise));
        w += 0.2;
      }
      final series = [
        for (var i = 0; i < times.length; i++) _sample(times[i], weights[i]),
      ];
      final slow = ExtractionAnalyzer.analyze(
        series: series,
        profile: ExtractionProfile.defaults,
        flowWindowSeconds: 2.5,
        finished: true,
      );
      final fast = ExtractionAnalyzer.analyze(
        series: series,
        profile: ExtractionProfile.defaults,
        flowWindowSeconds: 0.5,
        finished: true,
      );
      expect(slow.flowWindowSeconds, 2.5);
      expect(fast.flowWindowSeconds, 0.5);
      expect(slow.peakFlow, lessThan(fast.peakFlow));
      final expected = FlowRateCalculator.forSeries(series, 2.5);
      expect(slow.flows, orderedEquals(expected));
    });

    test('metrics omit unsupported values and match measured data', () {
      final series = _seriesFromFlow(
        _demoLikeFlow,
        duration: 23,
        pressure: (_) => 8.0,
      );
      final analysis = ExtractionAnalyzer.analyze(
        series: series,
        profile: ExtractionProfile.defaults,
        finished: true,
      );
      final metrics = analysis.metrics(dose: 18);
      expect(metrics.dose, 18);
      expect(metrics.yieldGrams, closeTo(series.last.weight, 0.001));
      expect(metrics.extractionTime, closeTo(series.last.elapsed, 0.001));
      expect(
        metrics.averageFlow,
        closeTo(series.last.weight / series.last.elapsed, 0.001),
      );
      expect(metrics.peakFlow, closeTo(analysis.peakFlow, 0.001));
      expect(metrics.brewRatio, closeTo(series.last.weight / 18, 0.001));
      expect(metrics.pressure, 8.0);
      expect(metrics.preInfusionDuration, isNotNull);
      expect(metrics.brewingDuration, isNotNull);

      final empty = ExtractionAnalyzer.analyze(
        series: const [],
        profile: ExtractionProfile.defaults,
        finished: false,
      );
      final emptyMetrics = empty.metrics(dose: 18);
      expect(emptyMetrics.extractionTime, isNull);
      expect(emptyMetrics.yieldGrams, isNull);
      expect(emptyMetrics.averageFlow, isNull);
      expect(emptyMetrics.peakFlow, isNull);
      expect(emptyMetrics.pressure, isNull);
      expect(emptyMetrics.brewRatio, isNull);
      expect(emptyMetrics.preInfusionDuration, isNull);
      expect(emptyMetrics.brewingDuration, isNull);
      expect(emptyMetrics.dose, 18);
      expect(empty.activePhase, ExtractionState.idle);
    });

    test('markers expose phase boundaries and red critical phases only when data misses target', () {
      final series = _seriesFromFlow(_demoLikeFlow, duration: 23);
      final off = ExtractionAnalyzer.analyze(
        series: series,
        profile: ExtractionProfile.defaults.copyWith(
          mainExtraction: const PhaseConfig(
            minSeconds: 30,
            maxSeconds: 40,
            target: 2.0,
          ),
        ),
        finished: true,
      );
      expect(
        off.markers.any((m) =>
            m.kind == ExtractionMarkerKind.phaseBoundary && !m.critical),
        isTrue,
      );
      expect(
        off.markers.any((m) =>
            m.kind == ExtractionMarkerKind.criticalPhase &&
            m.critical &&
            m.phase == ExtractionState.mainExtraction),
        isTrue,
      );
    });

    test('forShot works for legacy curve-only shots', () {
      final shot = Shot(
        id: 'seed',
        date: DateTime(2026, 1, 1),
        dose: 18,
        yieldGrams: 36,
        duration: 22,
        ratio: 2,
        avgFlow: 36 / 22,
        peakFlow: 2.3,
        firstDrop: 2,
        preinfusion: 2,
        diagnosis: ShotDiagnosis.balanced,
        target: 36,
        curve: [
          for (var i = 0; i <= 60; i++)
            FlowSample(t: i * 0.4, weight: i * 0.6, flow: 1.5),
        ],
        demo: true,
      );
      final analysis = ExtractionAnalyzer.forShot(
        shot,
        profile: ExtractionProfile.defaults,
        flowWindowSeconds: 1.0,
      );
      expect(analysis.finished, isTrue);
      expect(analysis.series.length, shot.curve.length);
      expect(analysis.source, DataSource.demoScale);
    });
  });
}
