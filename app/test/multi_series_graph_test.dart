import 'dart:async';

import 'package:crema/analysis/extraction_analyzer.dart';
import 'package:crema/models/extraction_profile.dart';
import 'package:crema/models/time_series.dart';
import 'package:crema/services/pressure/pressure_data_source.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/widgets/profiling/multi_series_graph.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_fakes.dart';

class _TestPressureSource implements PressureDataSource {
  final _ctrl = StreamController<PressureReading>.broadcast(sync: true);
  bool _connected = true;

  @override
  String get id => 'test-pressure';

  @override
  String get displayName => 'Test Pressure Sensor';

  @override
  bool get isConnected => _connected;

  @override
  Stream<PressureReading> get readings => _ctrl.stream;

  @override
  Future<void> connect() async {
    _connected = true;
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
  }

  void emit(double bar, DateTime at) {
    _ctrl.add(PressureReading(bar: bar, timestamp: at));
  }

  void dispose() {
    _connected = false;
    _ctrl.close();
  }
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('IDLE graph shows empty state, target range and pressure unavailable',
      (tester) async {
    final empty = ExtractionAnalyzer.analyze(
      series: const [],
      profile: ExtractionProfile.defaults,
      flowWindowSeconds: 1.0,
      finished: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MultiSeriesExtractionGraph(
            analysis: empty,
            live: true,
            targetYield: 36.0,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('extraction-graph-unified')), findsOneWidget);
    expect(find.text('No samples yet'), findsOneWidget);
    expect(find.text('Graph builds as coffee lands'), findsOneWidget);
    expect(find.byKey(const ValueKey('pressure-unavailable-badge')), findsOneWidget);
    expect(find.text('Pressure unavailable'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('real pressure hides unavailable badge and renders pressure in tooltip',
      (tester) async {
    final base = DateTime(2026, 1, 1, 8);
    final samples = [
      TimeSeriesSample(
        timestamp: base,
        elapsed: 0,
        weight: 0,
        pressure: 2.0,
        state: ExtractionState.preInfusion,
        source: DataSource.bleScale,
      ),
      TimeSeriesSample(
        timestamp: base.add(const Duration(seconds: 2)),
        elapsed: 2,
        weight: 4,
        pressure: 6.5,
        state: ExtractionState.pressureBuildUp,
        source: DataSource.bleScale,
      ),
      TimeSeriesSample(
        timestamp: base.add(const Duration(seconds: 5)),
        elapsed: 5,
        weight: 12,
        pressure: 9.0,
        state: ExtractionState.mainExtraction,
        source: DataSource.bleScale,
      ),
    ];
    final analysis = ExtractionAnalyzer.analyze(
      series: samples,
      profile: ExtractionProfile.defaults,
      flowWindowSeconds: 1.0,
      finished: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MultiSeriesExtractionGraph(
            analysis: analysis,
            live: true,
            targetYield: 36.0,
            firstDripTime: 2.0,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('pressure-unavailable-badge')), findsNothing);
    final rect = tester.getRect(find.byKey(const ValueKey('extraction-graph-unified')));
    await tester.tapAt(rect.center);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('graph-tooltip')), findsOneWidget);
    expect(find.textContaining(' bar'), findsOneWidget);
    expect(find.text('36.0 g'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PRE_INFUSION records real samples on shared timeline and marks first drip',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final scale = ControllableScale();
    final repo = ShotRepository(prefs);
    await repo.load();
    final watch = FakeWatch();
    final phaseWatch = FakeWatch();
    final pressure = _TestPressureSource();
    final brew = BrewController(
      scale: scale,
      repository: repo,
      prefs: prefs,
      watch: watch,
      phaseWatch: phaseWatch,
      pressureSource: pressure,
    );
    addTearDown(brew.dispose);
    addTearDown(scale.dispose);
    addTearDown(pressure.dispose);
    brew.setAutoFinish(false);

    // Baseline 40 g on scale (cup weight not zero).
    final t0 = DateTime(2026, 1, 1, 9);
    scale.emit(40.0, at: t0, stable: true);
    brew.arm();
    await tester.pump();
    expect(brew.isArmed, isTrue);
    expect(brew.timeSeries, isEmpty);

    // Complete 0.7 s prep + 3 s countdown -> PRE_INFUSION (T0).
    phaseWatch.advance(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 60));
    expect(brew.isCountingDown, isTrue);
    phaseWatch.advance(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 60));
    expect(brew.isPreInfusing, isTrue);
    expect(brew.firstDripTime, isNull);

    // Pre-infusion readings recorded on shared shot timeline before first drip.
    watch.advance(const Duration(milliseconds: 500));
    scale.emit(40.02, at: t0.add(const Duration(milliseconds: 500)));
    watch.advance(const Duration(milliseconds: 500));
    scale.emit(40.01, at: t0.add(const Duration(seconds: 1)));
    await tester.pump();
    expect(brew.isPreInfusing, isTrue);
    expect(brew.timeSeries.length, greaterThanOrEqualTo(3));
    expect(brew.timeSeries.last.elapsed, closeTo(1.0, 0.01));

    // Confirm first drip (T1) -> EXTRACTION with shared timeline continuing.
    watch.advance(const Duration(milliseconds: 500));
    scale.emit(40.25, at: t0.add(const Duration(milliseconds: 1500)));
    watch.advance(const Duration(milliseconds: 500));
    scale.emit(40.75, at: t0.add(const Duration(seconds: 2)));
    await tester.pump();
    expect(brew.isExtracting, isTrue);
    expect(brew.firstDripTime, closeTo(2.0, 0.01));
    expect(brew.firstDripWeight, closeTo(0.75, 0.01));

    // Simultaneous weight, flow and pressure readings.
    for (var i = 1; i <= 4; i++) {
      watch.advance(const Duration(seconds: 1));
      final at = t0.add(Duration(seconds: 2 + i));
      pressure.emit(4.0 + i, at);
      scale.emit(40.75 + i * 2.5, at: at);
    }
    await tester.pump();
    expect(brew.totalElapsed, closeTo(4.0, 0.01));
    expect(brew.preInfusionElapsed, closeTo(2.0, 0.01));
    expect(brew.extractionElapsed, closeTo(4.0, 0.01));
    expect(brew.liveAnalysis.series.length, brew.liveAnalysis.flows.length);
    expect(brew.liveAnalysis.hasPressure, isTrue);

    await brew.stop();
    await tester.pump();
    expect(brew.isCompleted, isTrue);
    final saved = repo.shots.first;
    expect(saved.preInfusionSeconds, closeTo(2.0, 0.01));
    expect(saved.duration, closeTo(4.0, 0.01));
    expect(saved.totalDuration, closeTo(4.0, 0.01));
    expect(saved.firstDrop, closeTo(2.0, 0.01));
    expect(saved.firstDripWeight, closeTo(0.75, 0.01));
    expect(saved.timeSeries, isNotEmpty);
  });
}
