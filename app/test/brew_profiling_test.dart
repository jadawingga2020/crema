import 'dart:async';

import 'package:crema/analysis/extraction_analyzer.dart';
import 'package:crema/analysis/flow_rate_calculator.dart';
import 'package:crema/models/extraction_profile.dart';
import 'package:crema/models/scale_reading.dart';
import 'package:crema/models/shot.dart';
import 'package:crema/models/time_series.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/pressure/pressure_data_source.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWatch implements Stopwatch {
  Duration _elapsed = Duration.zero;
  bool _running = false;

  @override
  int get frequency => 1000000;

  @override
  int get elapsedTicks => _elapsed.inMicroseconds;

  @override
  Duration get elapsed => _elapsed;

  @override
  int get elapsedMicroseconds => _elapsed.inMicroseconds;

  @override
  int get elapsedMilliseconds => _elapsed.inMilliseconds;

  @override
  bool get isRunning => _running;

  @override
  void start() => _running = true;

  @override
  void stop() => _running = false;

  @override
  void reset() {
    _elapsed = Duration.zero;
    _running = false;
  }

  void advance(Duration duration) {
    if (_running) _elapsed += duration;
  }
}

/// Connected BLE-like scale driven directly by tests (real source).
class _TestScale extends ScaleController {
  final StreamController<ScaleReading> _testReadings =
      StreamController<ScaleReading>.broadcast(sync: true);
  double _testGrams = 0;

  @override
  Stream<ScaleReading> get readings => _testReadings.stream;

  @override
  ScaleStatus get status => ScaleStatus.connected;

  @override
  bool get isConnected => true;

  @override
  bool get isDemo => false;

  @override
  double get grams => _testGrams;

  void emit(double grams, DateTime at) {
    _testGrams = grams;
    _testReadings.add(
      ScaleReading(grams: grams, stable: false, timestamp: at, frame: 'test'),
    );
  }

  @override
  void dispose() {
    _testReadings.close();
    super.dispose();
  }
}

/// A stand-in for a future real pressure sensor. Only values the test emits
/// are recorded; nothing is derived or simulated by the controller.
class _FakePressureSource implements PressureDataSource {
  final StreamController<PressureReading> _controller =
      StreamController<PressureReading>.broadcast(sync: true);
  bool _connected = false;

  @override
  String get id => 'test-pressure';

  @override
  String get displayName => 'Test transducer';

  @override
  bool get isConnected => _connected;

  @override
  Stream<PressureReading> get readings => _controller.stream;

  @override
  Future<void> connect() async => _connected = true;

  @override
  Future<void> disconnect() async => _connected = false;

  void emit(double bar, DateTime at) {
    _controller.add(PressureReading(bar: bar, timestamp: at));
  }

  void dispose() => _controller.close();
}

typedef _Deps = ({
  _TestScale scale,
  ShotRepository repo,
  BrewController brew,
  _FakeWatch watch,
  SharedPreferences prefs,
});

Future<_Deps> _setUp({PressureDataSource? pressureSource}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final scale = _TestScale();
  final repo = ShotRepository(prefs);
  await repo.load();
  final watch = _FakeWatch();
  final brew = BrewController(
    scale: scale,
    repository: repo,
    prefs: prefs,
    watch: watch,
    pressureSource: pressureSource,
  );
  return (scale: scale, repo: repo, brew: brew, watch: watch, prefs: prefs);
}

/// Feeds realistic espresso-style readings into the scale.
/// Profile: pre-infusion ramp to 1.0 g, build-up to ~2.3 g/s, steady main
/// extraction, then a declining flow tail.
Future<void> _pullShot(
  _Deps deps, {
  _FakePressureSource? pressure,
  double tailSeconds = 3.0,
  DateTime? t0,
}) async {
  final start = t0 ?? DateTime.now();
  final baseline = 40.0;
  var elapsed = 0.0;
  var weight = 0.0;
  var lastGain = 0.0;

  void reading() {
    deps.scale.emit(
      baseline + weight,
      start.add(Duration(milliseconds: (elapsed * 1000).round())),
    );
  }

  deps.scale.emit(baseline, start);
  await deps.brew.start(baseline: baseline);

  const step = 0.1;
  // 0..20 s total target profile.
  while (elapsed < 20.0 + tailSeconds) {
    deps.watch.advance(const Duration(milliseconds: 100));
    elapsed += step;
    double flow;
    if (elapsed <= 2.0) {
      // Slow pre-infusion: reaches 1.0 g around 2.0 s.
      flow = 0.0;
      weight = 0.25 * elapsed * elapsed;
    } else if (elapsed <= 3.2) {
      // Build-up: flow climbs above the 1.70 g/s build-up target.
      flow = 1.0 + (elapsed - 2.0) * 1.05;
      weight += flow * step;
    } else if (elapsed <= 16.0) {
      // Main extraction around 2.0 g/s with mild noise.
      flow = 2.03 + ((elapsed * 10).round() % 3 - 1) * 0.02;
      weight += flow * step;
    } else {
      // Declining flow below the 1.65 g/s threshold.
      flow = 1.25;
      weight += flow * step;
    }
    reading();
    lastGain = elapsed;
    if (pressure != null) {
      pressure.emit(
        8.5 + (elapsed.clamp(0, 10) * 0.05),
        start.add(Duration(milliseconds: (elapsed * 1000).round() - 20)),
      );
    }
  }
  // Emit one last real reading at the end, then stop manually.
  expect(lastGain, greaterThan(0));
  deps.watch.advance(const Duration(milliseconds: 200));
  elapsed += 0.2;
  reading();
  await deps.brew.stop();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('live analysis derives phases from measured weight and saves a time-series',
      () async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    expect(deps.brew.liveAnalysis.isEmpty, isTrue);
    expect(deps.brew.timeSeries, isEmpty);

    await _pullShot(deps);

    expect(deps.brew.phase, BrewPhase.completed);
    final shot = deps.brew.lastShot;
    expect(shot, isNotNull);
    expect(shot!.timeSeries, isNotEmpty);
    expect(shot.timeSeries.length, lessThanOrEqualTo(240));
    expect(shot.hasTimeSeries, isTrue);

    // Every sample is a real BLE-source sample with derived flow and no
    // fabricated pressure.
    var previousTs = DateTime(2000);
    for (final sample in shot.timeSeries) {
      expect(sample.source, DataSource.bleScale);
      expect(sample.pressure, isNull);
      expect(sample.flowRate, isNotNull);
      expect(sample.timestamp.isAfter(previousTs), isTrue);
      previousTs = sample.timestamp;
    }

    final states = shot.timeSeries.map((s) => s.state).toSet();
    expect(states, contains(ExtractionState.preInfusion));
    expect(states, contains(ExtractionState.pressureBuildUp));
    expect(states, contains(ExtractionState.mainExtraction));
    expect(states, contains(ExtractionState.decliningFlow));
    expect(shot.timeSeries.last.state, ExtractionState.complete);

    // Saved shot round-trips through JSON with its time-series intact.
    final restored = Shot.fromJson(shot.toJson());
    expect(restored.timeSeries.length, shot.timeSeries.length);
    expect(restored.timeSeries.first.flowRate, shot.timeSeries.first.flowRate);
    expect(restored.timeSeries.last.state, ExtractionState.complete);

    // Analysis of the saved shot confirms phases without pressure.
    final analysis = ExtractionAnalyzer.forShot(
      shot,
      profile: deps.brew.profile,
      flowWindowSeconds: deps.brew.flowWindowSeconds,
    );
    expect(analysis.hasPressure, isFalse);
    expect(analysis.pressureSampleCount, 0);
    expect(analysis.preInfusion.confirmed, isTrue);
    expect(analysis.mainExtraction.confirmed, isTrue);
    expect(analysis.decliningFlow.confirmed, isTrue);
    expect(analysis.complete.confirmed, isTrue);
    final metrics = analysis.metrics(dose: shot.dose);
    expect(metrics.pressure, isNull);
    expect(metrics.averageFlow, isNotNull);
    expect(metrics.peakFlow, isNotNull);
    expect(metrics.brewRatio, closeTo(shot.yieldGrams / shot.dose, 1e-9));
  });

  test('injected pressure source records only its real readings', () async {
    final pressure = _FakePressureSource();
    addTearDown(pressure.dispose);
    final deps = await _setUp(pressureSource: pressure);
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    expect(deps.brew.pressureSource, same(pressure));
    expect(deps.brew.hasPressureSource, isFalse);

    // Readings before a shot starts are ignored.
    pressure.emit(4.0, DateTime(2026, 1, 1, 8, 59, 59));
    await pressure.connect();
    expect(deps.brew.hasPressureSource, isTrue);

    await _pullShot(deps, pressure: pressure);
    final shot = deps.brew.lastShot!;
    final withPressure =
        shot.timeSeries.where((s) => s.pressure != null).toList();
    expect(withPressure, isNotEmpty);
    for (final sample in withPressure) {
      expect(sample.pressure, inInclusiveRange(8.0, 10.5));
    }
    final analysis = ExtractionAnalyzer.forShot(
      shot,
      profile: deps.brew.profile,
      flowWindowSeconds: deps.brew.flowWindowSeconds,
    );
    expect(analysis.hasPressure, isTrue);
    expect(analysis.pressureSampleCount, withPressure.length);
    expect(analysis.metrics(dose: shot.dose).pressure, isNotNull);
  });

  test('profile and flow window persist and are sanitized', () async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    expect(deps.brew.profile.mainExtraction.target, 2.0);
    expect(deps.brew.flowWindowSeconds, FlowRateCalculator.defaultWindowSeconds);

    final custom = deps.brew.profile.copyWith(
      mainExtraction: const PhaseConfig(
        minSeconds: 12,
        maxSeconds: 24,
        target: 2.15,
      ),
    );
    deps.brew.setProfile(custom);
    deps.brew.setFlowWindow(2.25);
    expect(deps.brew.profile.mainExtraction.target, 2.15);
    expect(deps.brew.flowWindowSeconds, 2.25);
    expect(deps.prefs.getString('crema.extractionProfile'), isNotNull);
    expect(deps.prefs.getDouble('crema.flowWindow'), 2.25);

    // Out-of-range window clamps to the supported range.
    deps.brew.setFlowWindow(99);
    expect(deps.brew.flowWindowSeconds, FlowRateCalculator.maxWindowSeconds);

    // A fresh controller restores both preferences.
    final restored = BrewController(
      scale: deps.scale,
      repository: deps.repo,
      prefs: deps.prefs,
      watch: _FakeWatch(),
    );
    addTearDown(restored.dispose);
    expect(restored.profile.mainExtraction.target, 2.15);
    expect(restored.profile.mainExtraction.minSeconds, 12);
    expect(restored.profile.mainExtraction.maxSeconds, 24);
    expect(restored.flowWindowSeconds, FlowRateCalculator.maxWindowSeconds);
  });

  test('changing the flow window recomputes live flow without re-ingesting',
      () async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    final start = DateTime(2026, 1, 1, 9, 0, 0);
    deps.scale.emit(40.0, start);
    await deps.brew.start(baseline: 40.0);
    var weight = 0.0;
    for (var i = 1; i <= 25; i++) {
      deps.watch.advance(const Duration(milliseconds: 100));
      // Bursty increments: alternating 0.1 g and 0.3 g per 100 ms.
      weight += i.isEven ? 0.1 : 0.3;
      deps.scale.emit(
        40.0 + weight,
        start.add(Duration(milliseconds: i * 100)),
      );
    }
    final before = deps.brew.liveAnalysis;
    expect(before.flowWindowSeconds, 1.0);
    expect(before.flows.length, greaterThan(2));

    deps.brew.setFlowWindow(1.75);
    final after = deps.brew.liveAnalysis;
    expect(after.flowWindowSeconds, 1.75);
    expect(after.flows.length, before.flows.length);
    expect(after.flows.last, isNot(closeTo(before.flows.last, 0.0001)));
    expect(after.maxTime, before.maxTime);

    // Stepping back to the default recovers the original derived flow.
    deps.brew.setFlowWindow(1.0);
    expect(
      deps.brew.liveAnalysis.flows.last,
      closeTo(before.flows.last, 0.0001),
    );

    deps.brew.reset();
  });

  test('legacy curve-only shots still analyse without invented pressure', () {
    final date = DateTime(2026, 1, 2, 8, 30);
    final legacy = Shot(
      id: 'legacy',
      date: date,
      dose: 18,
      yieldGrams: 36,
      duration: 25,
      ratio: 2,
      avgFlow: 1.44,
      peakFlow: 2.2,
      firstDrop: 2.0,
      preinfusion: 2.0,
      diagnosis: ShotDiagnosis.balanced,
      curve: const [
        FlowSample(t: 0, weight: 0, flow: 0),
        FlowSample(t: 2, weight: 1.0, flow: 0.5),
        FlowSample(t: 4, weight: 5.0, flow: 2.0),
        FlowSample(t: 25, weight: 36.0, flow: 1.2),
      ],
      demo: true,
    );
    expect(legacy.hasTimeSeries, isFalse);
    final series = legacy.effectiveSeries;
    expect(series.length, legacy.curve.length);
    expect(series.first.timestamp, date);
    expect(series.last.timestamp, date.add(const Duration(seconds: 25)));
    expect(series.every((s) => s.pressure == null), isTrue);
    expect(series.every((s) => s.source == DataSource.demoScale), isTrue);

    final analysis = ExtractionAnalyzer.forShot(
      legacy,
      profile: ExtractionProfile.defaults,
    );
    expect(analysis.finished, isTrue);
    expect(analysis.hasPressure, isFalse);
    expect(analysis.series.length, 4);

    // Serializing a legacy shot never adds a timeSeries key.
    expect(legacy.toJson().containsKey('timeSeries'), isFalse);
    expect(Shot.fromJson(legacy.toJson()).effectiveSeries.length, 4);
  });
}
