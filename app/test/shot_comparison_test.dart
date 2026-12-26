import 'dart:convert';

import 'package:crema/analysis/comparison_graph_data.dart';
import 'package:crema/analysis/shot_comparison.dart';
import 'package:crema/analysis/shot_comparison_report.dart';
import 'package:crema/l10n/app_language.dart';
import 'package:crema/l10n/app_strings.dart';
import 'package:crema/models/shot.dart';
import 'package:crema/models/time_series.dart';
import 'package:crema/screens/history_screen.dart';
import 'package:crema/screens/shot_comparison_screen.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/theme/app_theme.dart';
import 'package:crema/widgets/comparison/overlay_extraction_graph.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _RepoDeps = ({ShotRepository repo, SharedPreferences prefs});

Shot _shot({
  required String id,
  required DateTime date,
  double dose = 18,
  double yieldGrams = 36,
  double duration = 27,
  double ratio = 0,
  double avgFlow = 1.33,
  double peakFlow = 2.2,
  double firstDrop = 2.5,
  double preInfusionSeconds = 2.5,
  double? firstDripWeight,
  int? countdownSeconds,
  String? scaleName,
  String? scaleId,
  DateTime? startedAt,
  DateTime? firstDripAt,
  DateTime? completedAt,
  double target = 36,
  int cremaScore = 3,
  int cremaColor = 1,
  List<String> tastes = const ['Sweet'],
  String note = 'Sweet and balanced.',
  List<FlowSample> curve = const [],
  List<TimeSeriesSample> timeSeries = const [],
  bool demo = false,
  bool favorite = false,
}) {
  return Shot(
    id: id,
    date: date,
    dose: dose,
    yieldGrams: yieldGrams,
    duration: duration,
    ratio: ratio != 0 ? ratio : (dose > 0 ? yieldGrams / dose : 0),
    avgFlow: avgFlow,
    peakFlow: peakFlow,
    firstDrop: firstDrop,
    preinfusion: firstDrop,
    diagnosis: ShotDiagnosis.balanced,
    preInfusionSeconds: preInfusionSeconds,
    firstDripWeight: firstDripWeight,
    countdownSeconds: countdownSeconds,
    scaleName: scaleName,
    scaleId: scaleId,
    startedAt: startedAt,
    firstDripAt: firstDripAt,
    completedAt: completedAt,
    target: target,
    cremaScore: cremaScore,
    cremaColor: cremaColor,
    tastes: tastes,
    note: note,
    curve: curve,
    timeSeries: timeSeries,
    demo: demo,
    favorite: favorite,
  );
}

TimeSeriesSample _sample({
  required DateTime at,
  required double elapsed,
  required double weight,
  double? flow,
  double? pressure,
  DataSource source = DataSource.bleScale,
}) {
  return TimeSeriesSample(
    timestamp: at,
    elapsed: elapsed,
    weight: weight,
    flowRate: flow,
    pressure: pressure,
    state: ExtractionState.idle,
    source: source,
  );
}

/// A real measured shot with wall-clock timestamps and confirmed first drip.
Shot _measuredShot({
  required String id,
  required DateTime firstDrip,
  String? scaleName = 'Test Scale',
  double preInfusion = 3,
  double duration = 12,
  int sampleCount = 5,
  double maxWeight = 36,
  double dose = 18,
  bool withPressure = false,
  String note = 'Cocoa and caramel.',
  List<String> tastes = const ['Sweet', 'Chocolate'],
  bool demo = false,
}) {
  final started = firstDrip.subtract(
    Duration(milliseconds: (preInfusion * 1000).round()),
  );
  final samples = <TimeSeriesSample>[
    _sample(
      at: started,
      elapsed: 0,
      weight: 0,
      flow: 0,
      pressure: withPressure ? 1.5 : null,
    ),
    _sample(
      at: firstDrip,
      elapsed: preInfusion,
      weight: 0.8,
      flow: 0.6,
      pressure: withPressure ? 8.0 : null,
    ),
  ];
  final count = sampleCount < 2 ? 2 : sampleCount;
  for (var i = 1; i < count; i++) {
    final t = duration * i / (count - 1);
    final weight = 0.8 + (maxWeight - 0.8) * i / (count - 1);
    final flow = i == count - 1 ? 1.1 : 2.1;
    samples.add(
      _sample(
        at: firstDrip.add(Duration(milliseconds: (t * 1000).round())),
        elapsed: preInfusion + t,
        weight: weight,
        flow: flow,
        pressure: withPressure ? 8.5 - i * 0.3 : null,
      ),
    );
  }
  final completed = firstDrip.add(
    Duration(milliseconds: (duration * 1000).round()),
  );
  return _shot(
    id: id,
    date: completed,
    dose: dose,
    yieldGrams: maxWeight,
    duration: duration,
    avgFlow: maxWeight / duration,
    peakFlow: 2.2,
    firstDrop: preInfusion,
    preInfusionSeconds: preInfusion,
    firstDripWeight: 0.8,
    scaleName: scaleName,
    startedAt: started,
    firstDripAt: firstDrip,
    completedAt: completed,
    timeSeries: samples,
    note: note,
    tastes: tastes,
    demo: demo,
  );
}

Future<_RepoDeps> _repoWith(List<Shot> shots) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final repo = ShotRepository(prefs);
  await repo.load();
  await repo.clear();
  for (final shot in shots.reversed) {
    await repo.add(shot);
  }
  return (repo: repo, prefs: prefs);
}

Widget _wrap(
  ShotRepository repo, {
  double textScale = 1.0,
  Widget? home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ShotRepository>.value(value: repo),
    ],
    child: MaterialApp(
      theme: AppTheme.dark,
      home: Builder(
        builder: (context) {
          final child = home ?? const ShotComparisonScreen();
          if (textScale == 1.0) return child;
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child,
          );
        },
      ),
    ),
  );
}

void _setScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

String _cell(WidgetTester tester, String metric, String slot) {
  final text = tester.widget<Text>(
    find.byKey(ValueKey('comparison-$metric-$slot')),
  );
  return text.data ?? '';
}

OverlayGraphPainter _graphPainter(WidgetTester tester) {
  final custom = tester.widget<CustomPaint>(
    find.byKey(const ValueKey('comparison-graph-canvas')),
  );
  return custom.painter! as OverlayGraphPainter;
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  group('Comparison calculations', () {
    test('metrics match saved shot history and Difference is B minus A',
        () {
      final base = DateTime(2026, 4, 1, 8);
      final a = _shot(
        id: 'a',
        date: base,
        dose: 18.2,
        yieldGrams: 36.4,
        duration: 27.3,
        preInfusionSeconds: 3.4,
        avgFlow: 1.33,
      );
      final b = _shot(
        id: 'b',
        date: base.add(const Duration(days: 1)),
        dose: 19,
        yieldGrams: 38.5,
        duration: 30.1,
        preInfusionSeconds: 2.8,
        avgFlow: 1.28,
      );

      final metrics = ShotComparisonMetrics.fromShots(a, b);

      expect(metrics.dose.a, 18.2);
      expect(metrics.dose.b, 19.0);
      expect(metrics.dose.difference, closeTo(0.8, 1e-9));
      expect(metrics.yieldGrams.difference, closeTo(2.1, 1e-9));
      expect(metrics.ratio.a, closeTo(2.0, 1e-9));
      expect(metrics.ratio.b, closeTo(38.5 / 19, 1e-9));
      expect(metrics.ratio.difference, closeTo(38.5 / 19 - 2.0, 1e-9));
      expect(metrics.preInfusion.difference, closeTo(-0.6, 1e-9));
      expect(metrics.totalTime.difference, closeTo(2.8, 1e-9));
      expect(metrics.extractionTime.difference, closeTo(2.8, 1e-9));
      expect(metrics.averageFlow.difference, closeTo(-0.05, 1e-9));

      expect(formatComparisonValue(ComparisonMetricKind.dose, 18.2), '18.2 g');
      expect(
        formatComparisonValue(ComparisonMetricKind.ratio, 38.5 / 19),
        '1:2.03',
      );
      expect(
        formatComparisonDifference(ComparisonMetricKind.dose, 0.8),
        '+0.8 g',
      );
      expect(
        formatComparisonDifference(ComparisonMetricKind.preInfusion, -0.6),
        '−0.6 s',
      );
      expect(
        formatComparisonDifference(ComparisonMetricKind.ratio, 38.5 / 19 - 2),
        '+0.03',
      );
      expect(
        formatComparisonDifference(ComparisonMetricKind.averageFlow, -0.05),
        '−0.05 g/s',
      );
      expect(
        formatComparisonDifference(ComparisonMetricKind.dose, 0),
        '0.0 g',
      );
      expect(formatComparisonValue(ComparisonMetricKind.dose, null), '—');
      expect(formatComparisonDifference(ComparisonMetricKind.dose, null), '—');
    });

    test('difference uses raw values before rounding for display', () {
      final base = DateTime(2026, 4, 1, 8);
      final a = _shot(id: 'a', date: base, dose: 18.04, yieldGrams: 36.08);
      final b = _shot(id: 'b', date: base, dose: 18.06, yieldGrams: 36.12);
      final metrics = ShotComparisonMetrics.fromShots(a, b);
      expect(metrics.dose.difference, closeTo(0.02, 1e-9));
      expect(formatComparisonDifference(ComparisonMetricKind.dose, metrics.dose.difference), '+0.0 g');
      // Rounding both inputs first would have produced +0.1 g instead.
      expect(formatComparisonValue(ComparisonMetricKind.dose, metrics.dose.a), '18.0 g');
      expect(formatComparisonValue(ComparisonMetricKind.dose, metrics.dose.b), '18.1 g');
    });

    test('selection prevents choosing the same shot for A and B', () {
      final base = DateTime(2026, 4, 1, 8);
      final s1 = _shot(id: 's1', date: base);
      final s2 = _shot(id: 's2', date: base.add(const Duration(days: 1)));
      final s3 = _shot(id: 's3', date: base.add(const Duration(days: 2)));
      final shots = [s1, s2, s3];

      final duplicate = resolveComparisonPair(shots, aId: 's1', bId: 's1');
      expect(duplicate.a!.id, 's1');
      expect(duplicate.b!.id, isNot('s1'));
      expect(duplicate.b!.id, 's2');

      final stale = resolveComparisonPair(shots, aId: 'missing', bId: 's1');
      expect(stale.a!.id, 's1');
      expect(stale.b!.id, 's2');

      final defaultPair = resolveComparisonPair(shots);
      expect(defaultPair.a!.id, 's1');
      expect(defaultPair.b!.id, 's2');

      final single = resolveComparisonPair([s1]);
      expect(single.a!.id, 's1');
      expect(single.b, isNull);

      final empty = resolveComparisonPair(const []);
      expect(empty.a, isNull);
      expect(empty.b, isNull);
    });

    test('graph aligns to confirmed first drip timestamps with real samples', () {
      final firstDrop = DateTime(2026, 4, 1, 8, 0, 3);
      final a = _measuredShot(id: 'a', firstDrip: firstDrop, sampleCount: 4);
      final b = _measuredShot(
        id: 'b',
        firstDrip: firstDrop.add(const Duration(milliseconds: 200)),
        sampleCount: 8,
      );
      final rawBefore = [
        for (final s in a.timeSeries)
          '${s.timestamp.toIso8601String()}|${s.elapsed}|${s.weight}|${s.flowRate}',
      ];

      final graph = ComparisonGraphData.fromShots(a, b);

      expect(graph.a.alignment, ComparisonAlignment.firstDripTimestamp);
      expect(graph.b.alignment, ComparisonAlignment.firstDripTimestamp);
      expect(graph.a.hasFirstDripMarker, isTrue);
      expect(graph.b.hasFirstDripMarker, isTrue);
      expect(graph.hasFirstDripMarker, isTrue);
      expect(graph.anyFallback, isFalse);
      expect(graph.a.rawSampleCount, 5);
      expect(graph.a.samples.first.time, closeTo(0, 1e-9));
      expect(graph.a.samples.last.time, closeTo(12, 1e-9));
      expect(graph.a.samples.any((s) => s.time < 0), isFalse);
      // Independent sample counts/offsets are kept as saved, without padding.
      expect(graph.a.samples.length, 4);
      expect(graph.b.samples.length, 8);
      expect(graph.b.samples.first.time, closeTo(0, 1e-9));
      // Stored flow samples are used directly from the saved shot.
      expect(graph.a.samples.last.flow, 1.1);
      expect(graph.a.samples.last.weight, closeTo(36, 1e-9));

      final rawAfter = [
        for (final s in a.timeSeries)
          '${s.timestamp.toIso8601String()}|${s.elapsed}|${s.weight}|${s.flowRate}',
      ];
      expect(rawAfter, rawBefore);
    });

    test('graph documents fallback alignment when first-drip timestamp is missing',
        () {
      final t0 = DateTime(2026, 4, 1, 8);
      final elapsedShot = _shot(
        id: 'elapsed',
        date: t0,
        preInfusionSeconds: 2.5,
        timeSeries: [
          _sample(at: t0, elapsed: 0, weight: 0, flow: 0),
          _sample(
            at: t0.add(const Duration(seconds: 2)),
            elapsed: 2,
            weight: 0.2,
            flow: 0.1,
          ),
          _sample(
            at: t0.add(const Duration(milliseconds: 5500)),
            elapsed: 5.5,
            weight: 8.0,
            flow: 2.0,
          ),
        ],
      );
      final legacy = _shot(
        id: 'legacy',
        date: t0,
        preInfusionSeconds: 0,
        yieldGrams: 30,
        duration: 20,
        curve: const [
          FlowSample(t: 0, weight: 0, flow: 0),
          FlowSample(t: 5, weight: 7, flow: 1.8),
          FlowSample(t: 20, weight: 30, flow: 1.4),
        ],
        timeSeries: const [],
      );

      final elapsedGraph = ComparisonGraphData.fromShots(elapsedShot, legacy);
      expect(
        elapsedGraph.a.alignment,
        ComparisonAlignment.firstDripElapsedFallback,
      );
      expect(elapsedGraph.a.hasFirstDripMarker, isFalse);
      expect(elapsedGraph.a.rawSampleCount, 3);
      // Pre-infusion samples before the estimated first drip are not drawn on
      // the extraction-relative axis.
      expect(elapsedGraph.a.samples.length, 1);
      expect(elapsedGraph.a.samples.first.time, closeTo(3.0, 1e-9));

      expect(elapsedGraph.b.alignment, ComparisonAlignment.shotStartFallback);
      expect(elapsedGraph.b.hasFirstDripMarker, isFalse);
      expect(elapsedGraph.b.samples.length, 3);
      expect(
        elapsedGraph.b.samples.map((s) => s.time).toList(),
        [0.0, 5.0, 20.0],
      );
      // Legacy flow samples are preserved (not invented).
      expect(
        elapsedGraph.b.samples.map((s) => s.flow).toList(),
        [0.0, 1.8, 1.4],
      );
      expect(elapsedGraph.anyFallback, isTrue);
      expect(elapsedGraph.hasPressure, isFalse);
    });

    test('axis scales separate Weight grams and Flow grams per second', () {
      final weight = ComparisonAxisScale.fit(36);
      expect(weight.max, 40);
      expect(weight.step, 10);
      expect(weight.formatTick(40), '40');

      final flow = ComparisonAxisScale.fit(3.2);
      expect(flow.max, 4);
      expect(flow.step, 1);
      expect(flow.formatTick(3), '3');

      final time = ComparisonAxisScale.fit(30);
      expect(time.max, 40);
    });

    test('report is built only from actual shot data and favorite choice', () {
      final base = DateTime(2026, 4, 1, 8);
      final a = _shot(
        id: 'a',
        date: base,
        dose: 18,
        yieldGrams: 36,
        duration: 27,
        preInfusionSeconds: 3,
        avgFlow: 1.33,
        tastes: const ['Sweet'],
        note: 'Like honey.',
      );
      final b = _shot(
        id: 'b',
        date: base.add(const Duration(days: 1)),
        dose: 19,
        yieldGrams: 38,
        duration: 30,
        preInfusionSeconds: 2,
        avgFlow: 1.27,
        tastes: const ['Bitter'],
        note: 'A bit bitter.',
        favorite: true,
      );
      final report = buildShotComparisonReport(
        shotA: a,
        shotB: b,
        favorite: ComparisonChoice.b,
        graph: ComparisonGraphData.fromShots(a, b),
      );
      expect(report, contains('SHOT A · REFERENCE'));
      expect(report, contains('SHOT B · COMPARE'));
      expect(report, contains('Like honey.'));
      expect(report, contains('A bit bitter.'));
      expect(report, contains('Dose: 18.0 g → 19.0 g (+1.0 g)'));
      expect(report, contains('Favorite: Shot B'));
      expect(report, contains('Favorite: Yes'));
    });
  });

  group('Shot Comparison screen', () {
    testWidgets('selects two different shots and shows history metrics',
        (tester) async {
      _setScreen(tester, const Size(390, 844));
      final base = DateTime(2026, 4, 1, 8);
      final a = _measuredShot(
        id: 'shot-a',
        firstDrip: base,
        dose: 18,
        maxWeight: 36,
        note: 'Sweet first shot.',
      );
      final b = _measuredShot(
        id: 'shot-b',
        firstDrip: base.add(const Duration(hours: 1)),
        dose: 19,
        maxWeight: 38,
        duration: 30,
        note: 'Bitter second shot.',
      );
      final c = _measuredShot(
        id: 'shot-c',
        firstDrip: base.add(const Duration(hours: 2)),
        dose: 20,
        maxWeight: 40,
        duration: 31,
        note: 'Third shot.',
      );
      final deps = await _repoWith([a, b, c]);

      await tester.pumpWidget(_wrap(deps.repo));
      await tester.pumpAndSettle();

      expect(find.text('Shot Comparison'), findsOneWidget);
      expect(find.byKey(const ValueKey('comparison-shot-a')), findsOneWidget);
      expect(find.byKey(const ValueKey('comparison-shot-b')), findsOneWidget);
      expect(_cell(tester, 'dose', 'a'), '18.0 g');
      expect(_cell(tester, 'dose', 'b'), '19.0 g');
      expect(_cell(tester, 'yield', 'a'), '36.0 g');
      expect(_cell(tester, 'yield', 'b'), '38.0 g');
      expect(_cell(tester, 'totalTime', 'b'), '30.0 s');

      // Change Shot B to the third shot.
      await tester.ensureVisible(
        find.byKey(const ValueKey('comparison-shot-b')),
      );
      await tester.tap(find.byKey(const ValueKey('comparison-shot-b')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('comparison-picker-title')),
            )
            .data,
        'Select Shot B',
      );

      // Shot A is already selected for the other side and must stay blocked.
      expect(
        find.byKey(const ValueKey('comparison-pick-blocked-shot-a')),
        findsOneWidget,
      );
      expect(find.text('Already selected as Shot A'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('comparison-pick-shot-a')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('comparison-picker-title')),
            )
            .data,
        'Select Shot B',
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('comparison-pick-shot-c')),
      );
      await tester.tap(find.byKey(const ValueKey('comparison-pick-shot-c')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('comparison-picker-title')),
        findsNothing,
      );
      expect(_cell(tester, 'dose', 'b'), '20.0 g');
      expect(_cell(tester, 'dose', 'a'), '18.0 g');
      expect(_cell(tester, 'dose', 'diff'), '+2.0 g');
      expect(tester.takeException(), isNull);
    });

    testWidgets('missing values show — and legacy shots open without crashing',
        (tester) async {
      _setScreen(tester, const Size(390, 844));
      final t0 = DateTime(2026, 4, 1, 8);
      final legacyA = _shot(
        id: 'legacy-a',
        date: t0,
        dose: 18,
        yieldGrams: 0,
        duration: 0,
        avgFlow: 0,
        preInfusionSeconds: 0,
        firstDrop: 0,
        tastes: const [],
        note: '',
        curve: const [
          FlowSample(t: 0, weight: 0, flow: 0),
          FlowSample(t: 10, weight: 18, flow: 1.8),
        ],
      );
      final legacyB = _shot(
        id: 'legacy-b',
        date: t0.add(const Duration(days: 1)),
        dose: 18,
        yieldGrams: 0,
        duration: 0,
        avgFlow: 0,
        preInfusionSeconds: 0,
        firstDrop: 0,
        tastes: const [],
        note: '',
        curve: const [
          FlowSample(t: 0, weight: 0, flow: 0),
          FlowSample(t: 12, weight: 20, flow: 1.6),
        ],
      );
      final deps = await _repoWith([legacyA, legacyB]);

      await tester.pumpWidget(_wrap(deps.repo));
      await tester.pumpAndSettle();

      expect(_cell(tester, 'dose', 'a'), '18.0 g');
      expect(_cell(tester, 'yield', 'a'), '—');
      expect(_cell(tester, 'ratio', 'a'), '—');
      expect(_cell(tester, 'preInfusion', 'a'), '—');
      expect(_cell(tester, 'totalTime', 'a'), '—');
      expect(_cell(tester, 'extractionTime', 'a'), '—');
      expect(_cell(tester, 'averageFlow', 'a'), '—');
      expect(_cell(tester, 'yield', 'diff'), '—');
      expect(find.text('No note recorded'), findsNWidgets(2));
      expect(find.text('No flavor tags recorded'), findsNWidgets(2));

      final graph = tester
          .widget<OverlayExtractionGraph>(
            find.byType(OverlayExtractionGraph),
          )
          .data;
      expect(graph.a.alignment, ComparisonAlignment.shotStartFallback);
      expect(graph.a.hasFirstDripMarker, isFalse);
      expect(graph.hasFirstDripMarker, isFalse);
      expect(find.byKey(const ValueKey('comparison-first-drip-marker')), findsNothing);
      expect(find.textContaining('aligned to shot start'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'graph overlays real timestamps with unequal sample counts and mode controls',
        (tester) async {
      _setScreen(tester, const Size(390, 844));
      final firstDrop = DateTime(2026, 4, 1, 8, 0, 3);
      final a = _measuredShot(
        id: 'real-a',
        firstDrip: firstDrop,
        sampleCount: 4,
        maxWeight: 36,
      );
      final b = _measuredShot(
        id: 'real-b',
        firstDrip: firstDrop.add(const Duration(milliseconds: 150)),
        sampleCount: 9,
        maxWeight: 34,
        duration: 15,
      );
      final deps = await _repoWith([a, b]);

      await tester.pumpWidget(_wrap(deps.repo));
      await tester.pumpAndSettle();

      final graphWidget = tester.widget<OverlayExtractionGraph>(
        find.byType(OverlayExtractionGraph),
      );
      final data = graphWidget.data;
      expect(data.a.alignment, ComparisonAlignment.firstDripTimestamp);
      expect(data.b.alignment, ComparisonAlignment.firstDripTimestamp);
      expect(data.a.samples.length, 4);
      expect(data.b.samples.length, 9);
      expect(data.a.samples.first.time, closeTo(0, 1e-9));
      expect(data.b.samples.first.time, closeTo(0, 1e-9));
      expect(data.hasFirstDripMarker, isTrue);
      expect(
        find.byKey(const ValueKey('comparison-first-drip-marker')),
        findsOneWidget,
      );
      expect(
        find.textContaining('aligned to confirmed first drip timestamp'),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('comparison-mode-both')),
      );
      await tester.pumpAndSettle();
      var painter = _graphPainter(tester);
      expect(painter.mode, ComparisonGraphMode.both);
      expect(painter.showWeight, isTrue);
      expect(painter.showFlow, isTrue);
      expect(painter.showPressure, isFalse);
      expect(painter.labels.weight, 'Weight (g)');
      expect(painter.labels.flow, 'Flow (g/s)');
      expect(painter.labels.time, 'Time (s)');
      expect(painter.weightScale.max, greaterThanOrEqualTo(data.maxWeight));
      expect(painter.flowScale.max, greaterThanOrEqualTo(data.maxFlow));

      await tester.tap(find.byKey(const ValueKey('comparison-mode-flow')));
      await tester.pump();
      painter = _graphPainter(tester);
      expect(painter.mode, ComparisonGraphMode.flow);
      expect(painter.showWeight, isFalse);
      expect(painter.showFlow, isTrue);

      await tester.tap(find.byKey(const ValueKey('comparison-mode-weight')));
      await tester.pump();
      painter = _graphPainter(tester);
      expect(painter.mode, ComparisonGraphMode.weight);
      expect(painter.showWeight, isTrue);
      expect(painter.showFlow, isFalse);

      await tester.tap(find.byKey(const ValueKey('comparison-mode-both')));
      await tester.pump();
      painter = _graphPainter(tester);
      expect(painter.showWeight, isTrue);
      expect(painter.showFlow, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'graph warns when timestamps are missing and never fabricates pressure',
        (tester) async {
      _setScreen(tester, const Size(390, 844));
      final t0 = DateTime(2026, 4, 1, 8);
      final fallbackElapsed = _shot(
        id: 'fallback-elapsed',
        date: t0,
        preInfusionSeconds: 2.5,
        timeSeries: [
          _sample(at: t0, elapsed: 0, weight: 0, flow: 0),
          _sample(
            at: t0.add(const Duration(milliseconds: 5500)),
            elapsed: 5.5,
            weight: 8,
            flow: 2,
          ),
        ],
      );
      final fallbackStart = _shot(
        id: 'fallback-start',
        date: t0.add(const Duration(hours: 1)),
        preInfusionSeconds: 0,
        duration: 20,
        yieldGrams: 30,
        avgFlow: 1.5,
        curve: const [
          FlowSample(t: 0, weight: 0, flow: 0),
          FlowSample(t: 10, weight: 18, flow: 1.8),
          FlowSample(t: 20, weight: 30, flow: 1.2),
        ],
      );
      final deps = await _repoWith([fallbackElapsed, fallbackStart]);

      await tester.pumpWidget(_wrap(deps.repo));
      await tester.pumpAndSettle();

      final graph = tester
          .widget<OverlayExtractionGraph>(
            find.byType(OverlayExtractionGraph),
          )
          .data;
      expect(
        graph.a.alignment,
        ComparisonAlignment.firstDripElapsedFallback,
      );
      expect(graph.b.alignment, ComparisonAlignment.shotStartFallback);
      expect(graph.alignmentMixed, isTrue);
      expect(graph.anyFallback, isTrue);
      expect(graph.a.hasFirstDripMarker, isFalse);
      expect(graph.b.hasFirstDripMarker, isFalse);
      expect(graph.hasFirstDripMarker, isFalse);
      expect(graph.hasPressure, isFalse);

      expect(
        find.text(
          'Shared time axis · alignment differs between shots',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Shared time axis · first drip not recorded, aligned to shot start',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('comparison-first-drip-marker')),
        findsNothing,
      );
      expect(find.textContaining('Pressure'), findsNothing);
      final painter = _graphPainter(tester);
      expect(painter.showPressure, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('real pressure readings are shown only when saved by a sensor',
        (tester) async {
      _setScreen(tester, const Size(390, 844));
      final firstDrop = DateTime(2026, 4, 1, 8, 0, 3);
      final a = _measuredShot(
        id: 'pressure-a',
        firstDrip: firstDrop,
        withPressure: true,
      );
      final b = _measuredShot(
        id: 'pressure-b',
        firstDrip: firstDrop.add(const Duration(hours: 1)),
      );
      final deps = await _repoWith([a, b]);

      await tester.pumpWidget(_wrap(deps.repo));
      await tester.pumpAndSettle();

      final graph = tester
          .widget<OverlayExtractionGraph>(
            find.byType(OverlayExtractionGraph),
          )
          .data;
      expect(graph.hasPressure, isTrue);
      expect(find.text('Pressure (real sensor)'), findsOneWidget);
      expect(_graphPainter(tester).showPressure, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('favorite and export persist and use real data', (tester) async {
      _setScreen(tester, const Size(390, 844));
      final base = DateTime(2026, 4, 1, 8);
      final a = _measuredShot(
        id: 'fav-a',
        firstDrip: base,
        dose: 18,
        maxWeight: 36,
        note: 'Syrupy body.',
        tastes: const ['Sweet'],
      );
      final b = _measuredShot(
        id: 'fav-b',
        firstDrip: base.add(const Duration(hours: 1)),
        dose: 19,
        maxWeight: 38,
        duration: 30,
        note: 'Long finish.',
        tastes: const ['Bitter'],
      );
      final deps = await _repoWith([a, b]);

      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<Object?, Object?>;
          copied = args['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.pumpWidget(_wrap(deps.repo));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('comparison-favorite-a')),
      );
      await tester.pumpAndSettle();
      expect(find.text('☆ Mark Shot A as Favorite'), findsOneWidget);
      expect(find.text('☆ Mark Shot B as Favorite'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('comparison-favorite-a')));
      await tester.pumpAndSettle();
      expect(find.text('★ Shot A is Favorite'), findsOneWidget);
      expect(
        deps.repo.shots.firstWhere((s) => s.id == 'fav-a').favorite,
        isTrue,
      );
      expect(
        deps.repo.shots.firstWhere((s) => s.id == 'fav-b').favorite,
        isFalse,
      );

      // Persisted favorite survives a fresh repository load.
      final reloaded = ShotRepository(deps.prefs);
      await reloaded.load();
      expect(
        reloaded.shots.firstWhere((s) => s.id == 'fav-a').favorite,
        isTrue,
      );
      expect(
        reloaded.shots.firstWhere((s) => s.id == 'fav-b').favorite,
        isFalse,
      );

      // Let the favorite snackbar clear so it cannot cover the next control.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Choosing B moves the favorite to B and clears A.
      await tester.ensureVisible(
        find.byKey(const ValueKey('comparison-favorite-b')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('comparison-favorite-b')));
      await tester.pumpAndSettle();
      expect(find.text('★ Shot B is Favorite'), findsOneWidget);
      expect(
        deps.repo.shots.firstWhere((s) => s.id == 'fav-a').favorite,
        isFalse,
      );
      expect(
        deps.repo.shots.firstWhere((s) => s.id == 'fav-b').favorite,
        isTrue,
      );

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('comparison-export-bottom')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('comparison-export-bottom')),
      );
      await tester.pumpAndSettle();

      expect(copied, isNotNull);
      expect(copied!, contains('CREMA · SHOT COMPARISON REPORT'));
      expect(copied!, contains('SHOT A · REFERENCE'));
      expect(copied!, contains('SHOT B · COMPARE'));
      expect(copied!, contains('Syrupy body.'));
      expect(copied!, contains('Long finish.'));
      expect(copied!, contains('Dose: 18.0 g → 19.0 g (+1.0 g)'));
      expect(copied!, contains('Favorite: Shot B'));
      expect(find.text('Comparison report copied'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('layout fits a compact screen and large text without overflow',
        (tester) async {
      _setScreen(tester, const Size(320, 568));
      final base = DateTime(2026, 4, 1, 8);
      final a = _measuredShot(
        id: 'compact-a',
        firstDrip: base,
        note:
            'A very long tasting note describing caramel, cocoa, a syrupy body and a lingering sweet finish.',
        tastes: const ['Sweet', 'Chocolate', 'Balanced', 'Fruity'],
      );
      final b = _measuredShot(
        id: 'compact-b',
        firstDrip: base.add(const Duration(hours: 1)),
        note:
            'Another long tasting note with bright acidity, berry notes and a dry finish.',
        tastes: const ['Sour', 'Fruity', 'Bitter'],
      );
      final deps = await _repoWith([a, b]);

      await tester.pumpWidget(
        _wrap(deps.repo, textScale: 1.25),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final scrollable = find.byType(SingleChildScrollView).first;
      for (var i = 0; i < 8; i++) {
        await tester.drag(scrollable, const Offset(0, -420));
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.takeException(), isNull);
      }
      await tester.ensureVisible(
        find.byKey(const ValueKey('comparison-export-bottom')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Export Comparison'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty history shows a clear two-shots-needed state',
        (tester) async {
      _setScreen(tester, const Size(390, 844));
      final deps = await _repoWith(const []);

      await tester.pumpWidget(_wrap(deps.repo));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('comparison-empty')), findsOneWidget);
      expect(find.text('Two shots needed'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('comparison-export-bottom')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('history exposes the Shot Comparison entry', (tester) async {
      _setScreen(tester, const Size(390, 844));
      final base = DateTime(2026, 4, 1, 8);
      final a = _measuredShot(id: 'nav-a', firstDrip: base);
      final b = _measuredShot(
        id: 'nav-b',
        firstDrip: base.add(const Duration(hours: 1)),
      );
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = ShotRepository(prefs);
      await repo.load();
      await repo.clear();
      await repo.add(b);
      await repo.add(a);
      final scale = ScaleController();
      final brew = BrewController(
        scale: scale,
        repository: repo,
        prefs: prefs,
      );
      addTearDown(() {
        brew.dispose();
        scale.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ScaleController>.value(value: scale),
            ChangeNotifierProvider<ShotRepository>.value(value: repo),
            ChangeNotifierProvider<BrewController>.value(value: brew),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: HistoryScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final entry = find.byKey(const ValueKey('history-compare-button'));
      expect(entry, findsOneWidget);
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();

      expect(find.byType(ShotComparisonScreen), findsOneWidget);
      expect(find.text('Shot Comparison'), findsOneWidget);
      expect(find.byKey(const ValueKey('comparison-shot-a')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('Thai comparison copy is present', () {
      final th = AppStrings(AppLanguage.th);
      expect(th.comparisonTitle, 'เปรียบเทียบช็อต');
      expect(th.comparisonExport, 'ส่งออกการเปรียบเทียบ');
      expect(th.comparisonNoNote, 'ไม่ได้บันทึกโน้ต');
      expect(th.comparisonAxisWeight, contains('g'));
      expect(th.comparisonAxisFlow, contains('g/s'));
      final en = AppStrings(AppLanguage.en);
      expect(en.comparisonTitle, 'Shot Comparison');
      expect(en.comparisonAxisFlow, 'Flow (g/s)');
    });

    test('saved JSON stays backward compatible with favorite field', () {
      final base = DateTime(2026, 4, 1, 8);
      final legacyJson = jsonDecode(
        jsonEncode({
          'id': 'legacy',
          'date': base.toIso8601String(),
          'dose': 18,
          'yield': 36,
          'duration': 27,
          'ratio': 2,
          'avgFlow': 1.33,
          'peakFlow': 2,
          'firstDrop': 2,
          'preinfusion': 2,
          'diagnosis': 'balanced',
        }),
      ) as Map<String, dynamic>;
      final legacy = Shot.fromJson(legacyJson);
      expect(legacy.favorite, isFalse);
      expect(legacy.preInfusionSeconds, 0);
      expect(legacy.timeSeries, isEmpty);

      final favorite = legacy.copyWith(favorite: true);
      expect(favorite.favorite, isTrue);
      final roundTrip = Shot.fromJson(
        jsonDecode(jsonEncode(favorite.toJson())) as Map<String, dynamic>,
      );
      expect(roundTrip.favorite, isTrue);
      final notFavorite = favorite.copyWith(favorite: false).toJson();
      expect(notFavorite.containsKey('favorite'), isFalse);
    });

    testWidgets('swap button exchanges Shot A and Shot B', (tester) async {
      final base = DateTime(2026, 4, 2, 9);
      final shot1 = _measuredShot(
        id: 'swap-a',
        firstDrip: base,
        dose: 18,
        maxWeight: 36,
        duration: 24,
      );
      final shot2 = _measuredShot(
        id: 'swap-b',
        firstDrip: base.add(const Duration(hours: 1)),
        dose: 19,
        maxWeight: 40,
        duration: 28,
      );
      final deps = await _repoWith([shot1, shot2]);

      await tester.pumpWidget(
        _wrap(
          deps.repo,
          home: ShotComparisonScreen(
            initialShotAId: shot1.id,
            initialShotBId: shot2.id,
          ),
        ),
      );
      await tester.pumpAndSettle();

      Text textFor(String key) =>
          tester.widget<Text>(find.byKey(ValueKey(key)));
      expect(textFor('comparison-dose-a').data, '18.0 g');
      expect(textFor('comparison-dose-b').data, '19.0 g');
      expect(textFor('comparison-dose-diff').data, '+1.0 g');

      final swap = find.byKey(const ValueKey('comparison-swap-button'));
      await tester.ensureVisible(swap);
      await tester.pumpAndSettle();
      await tester.tap(swap);
      await tester.pumpAndSettle();

      expect(textFor('comparison-dose-a').data, '19.0 g');
      expect(textFor('comparison-dose-b').data, '18.0 g');
      expect(textFor('comparison-dose-diff').data, '−1.0 g');
    });

    testWidgets('toggling legend pills and tapping graph inspects real values',
        (tester) async {
      final base = DateTime(2026, 4, 2, 10);
      final shotA = _measuredShot(
        id: 'inspect-a',
        firstDrip: base,
        duration: 10,
        sampleCount: 6,
        maxWeight: 30,
      );
      final shotB = _measuredShot(
        id: 'inspect-b',
        firstDrip: base.add(const Duration(minutes: 30)),
        duration: 10,
        sampleCount: 6,
        maxWeight: 40,
      );
      final data = ComparisonGraphData.fromShots(shotA, shotB);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: SingleChildScrollView(
              child: OverlayExtractionGraph(data: data),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('comparison-inspect-hint')),
        findsOneWidget,
      );

      final gesture = find.byKey(const ValueKey('comparison-graph-gesture'));
      await tester.tapAt(tester.getCenter(gesture));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('comparison-inspect-readout')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('comparison-inspect-a')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('comparison-inspect-b')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('comparison-toggle-a')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('comparison-inspect-a')), findsNothing);
      expect(
        find.byKey(const ValueKey('comparison-inspect-b')),
        findsOneWidget,
      );
    });

    test('comparison report includes optional user note', () {
      final base = DateTime(2026, 4, 2, 11);
      final a = _measuredShot(id: 'n1', firstDrip: base);
      final b = _measuredShot(
        id: 'n2',
        firstDrip: base.add(const Duration(minutes: 10)),
      );
      final report = buildShotComparisonReport(
        shotA: a,
        shotB: b,
        favorite: ComparisonChoice.b,
        comparisonNote: 'Grind 2 clicks finer tomorrow.',
      );
      expect(report, contains('Note: Grind 2 clicks finer tomorrow.'));
      expect(report, contains('Favorite: Shot B'));
    });
  });
}
