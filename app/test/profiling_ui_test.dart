import 'package:crema/l10n/app_language.dart';
import 'package:crema/l10n/app_strings.dart';
import 'package:crema/models/shot.dart';
import 'package:crema/models/time_series.dart';
import 'package:crema/screens/extraction_lab_screen.dart';
import 'package:crema/screens/history_screen.dart';
import 'package:crema/screens/result_screen.dart';
import 'package:crema/screens/settings_screen.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/theme/app_theme.dart';
import 'package:crema/widgets/profiling/chart_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _Deps = ({
  ScaleController scale,
  ShotRepository repo,
  BrewController brew,
  SharedPreferences prefs,
});

Future<_Deps> _setUp({Map<String, Object> initial = const {}}) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final scale = ScaleController();
  final repo = ShotRepository(prefs);
  await repo.load();
  final brew = BrewController(scale: scale, repository: repo, prefs: prefs);
  return (scale: scale, repo: repo, brew: brew, prefs: prefs);
}

Widget _wrap(_Deps deps, Widget child) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ScaleController>.value(value: deps.scale),
      ChangeNotifierProvider<ShotRepository>.value(value: deps.repo),
      ChangeNotifierProvider<BrewController>.value(value: deps.brew),
    ],
    child: MaterialApp(theme: AppTheme.dark, home: child),
  );
}

/// A measured Bluetooth-scale shot with real-looking weight samples across all
/// five phases and no pressure sensor.
Shot _sampleShot() {
  final start = DateTime.now().subtract(const Duration(hours: 2));
  final samples = <TimeSeriesSample>[];
  var weight = 0.0;
  const step = 0.25;
  const total = 21.0;
  for (var i = 0; i * step <= total + 1e-9; i++) {
    final t = i * step;
    double flow;
    if (t <= 2.0) {
      flow = 0;
      weight = 0.25 * t * t;
    } else if (t <= 3.2) {
      flow = 1.0 + (t - 2.0) * 1.05;
      weight += flow * step;
    } else if (t <= 16.0) {
      flow = 2.02;
      weight += flow * step;
    } else {
      flow = 1.25;
      weight += flow * step;
    }
    samples.add(
      TimeSeriesSample(
        timestamp: start.add(Duration(milliseconds: (t * 1000).round())),
        elapsed: t,
        weight: double.parse(weight.toStringAsFixed(3)),
        state: ExtractionState.idle,
        source: DataSource.bleScale,
      ),
    );
  }
  final yieldGrams = samples.last.weight;
  return Shot(
    id: 'ui-test-shot',
    date: start,
    dose: 18,
    yieldGrams: yieldGrams,
    duration: total,
    ratio: yieldGrams / 18,
    avgFlow: yieldGrams / total,
    peakFlow: 2.26,
    firstDrop: 1.0,
    preinfusion: 1.0,
    diagnosis: ShotDiagnosis.balanced,
    target: 36,
    curve: const [],
    timeSeries: samples,
  );
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  group('ChartViewport', () {
    test('zoom keeps the focus time anchored and clamps to the full range', () {
      const full = ChartViewport(start: 0, end: 20);
      final zoomed = full.zoomAt(2.0, focusTime: 10, totalMax: 20);
      expect(zoomed.span, closeTo(10, 1e-9));
      expect(zoomed.start, closeTo(5, 1e-9));
      expect(zoomed.end, closeTo(15, 1e-9));

      final edge = full.zoomAt(4.0, focusTime: 20, totalMax: 20);
      expect(edge.span, closeTo(5, 1e-9));
      expect(edge.end, closeTo(20, 1e-9));

      // Never zooms tighter than the minimum span.
      final tiny = full.zoomAt(100, focusTime: 5, totalMax: 20);
      expect(tiny.span, closeTo(2, 1e-9));
    });

    test('pan slides inside bounds and never leaves the shot range', () {
      const zoomed = ChartViewport(start: 5, end: 15);
      final later = zoomed.panBy(3, totalMax: 20);
      expect(later.start, closeTo(8, 1e-9));
      expect(later.end, closeTo(18, 1e-9));
      final clamped = later.panBy(50, totalMax: 20);
      expect(clamped.start, closeTo(10, 1e-9));
      expect(clamped.end, closeTo(20, 1e-9));
      final early = clamped.panBy(-99, totalMax: 20);
      expect(early.start, closeTo(0, 1e-9));
      expect(early.end, closeTo(10, 1e-9));
    });

    test('full viewport follows data with a 10 s minimum', () {
      expect(ChartViewport.full(chartTotalMax(0)).span, 10);
      expect(ChartViewport.full(chartTotalMax(21)).span, closeTo(22.05, 1e-9));
    });
  });

  testWidgets(
    'saved lab: unified multi-series graph, tooltip, zoom and pressure unavailable',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final deps = await _setUp();
      addTearDown(deps.brew.dispose);
      addTearDown(deps.scale.dispose);

      await tester.pumpWidget(
        _wrap(deps, ExtractionLabScreen(shot: _sampleShot())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Measured data'), findsOneWidget);
      expect(find.text('Bluetooth scale'), findsOneWidget);
      final unified = find.byKey(const ValueKey('extraction-graph-unified'));
      expect(unified, findsOneWidget);
      expect(find.byKey(const ValueKey('graph-mode-weight')), findsNothing);
      expect(find.byKey(const ValueKey('graph-mode-flow')), findsNothing);
      expect(find.byKey(const ValueKey('graph-mode-pressure')), findsNothing);
      expect(find.byKey(const ValueKey('graph-mode-compare')), findsNothing);
      expect(
        find.byKey(const ValueKey('pressure-unavailable-badge')),
        findsOneWidget,
      );
      expect(find.text('Pressure unavailable'), findsOneWidget);
      expect(find.textContaining('inferred from flow'), findsOneWidget);
      expect(find.text('AVERAGE FLOW'), findsOneWidget);
      expect(find.text('PEAK FLOW'), findsOneWidget);
      expect(find.text('Extraction phases'), findsOneWidget);
      expect(find.text('Professional metrics'), findsOneWidget);
      expect(find.text('Pressure build-up'), findsOneWidget);
      expect(find.text('Pre-infusion'), findsOneWidget);
      expect(find.text('Main extraction'), findsOneWidget);
      expect(find.text('Declining flow'), findsOneWidget);
      expect(find.text('Extraction complete'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tap selects the nearest sample and shows the unified value tooltip
      // with Timestamp, Weight, Flow, unavailable Pressure and Target Yield.
      final rect = tester.getRect(unified);
      await tester.tapAt(rect.center);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('graph-tooltip')), findsOneWidget);
      final tooltipTexts = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('graph-tooltip')),
              matching: find.byType(Text),
            ),
          )
          .map((t) => t.data ?? '')
          .toList();
      expect(tooltipTexts.any((t) => t.endsWith(' s')), isTrue);
      expect(tooltipTexts.any((t) => t.endsWith(' g')), isTrue);
      expect(tooltipTexts.any((t) => t.endsWith(' g/s')), isTrue);
      expect(tooltipTexts.any((t) => t == '—'), isTrue);
      expect(tooltipTexts.any((t) => t == 'Target'), isTrue);

      // One-finger drag pans the window without throwing.
      await tester.drag(unified, const Offset(-40, 0));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      // Double tap resets zoom/pan and clears the selection tooltip.
      await tester.tapAt(rect.center);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('graph-tooltip')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('flow window slider recomputes and persists flow smoothing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    await tester.pumpWidget(
      _wrap(deps, ExtractionLabScreen(shot: _sampleShot())),
    );
    await tester.pumpAndSettle();
    expect(find.text('1.00 s'), findsOneWidget);
    expect(deps.brew.flowWindowSeconds, 1.0);

    final slider = find.byKey(const ValueKey('flow-window-slider'));
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    final rect = tester.getRect(slider);
    await tester.tapAt(Offset(rect.right - 10, rect.center.dy));
    await tester.pumpAndSettle();

    expect(deps.brew.flowWindowSeconds, greaterThan(2.0));
    expect(
      deps.prefs.getDouble('crema.flowWindow'),
      deps.brew.flowWindowSeconds,
    );
    final label = tester.widget<Text>(
      find.byKey(const ValueKey('flow-window-value')),
    );
    expect(label.data, '${deps.brew.flowWindowSeconds.toStringAsFixed(2)} s');
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings edits the profile, persists it and shows version v27', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    PackageInfo.setMockInitialValues(
      appName: 'Crema',
      packageName: 'com.thanawutwongkongkeaw.crema',
      version: '1.25.0',
      buildNumber: '27',
      buildSignature: '',
    );

    await tester.pumpWidget(_wrap(deps, Scaffold(body: SettingsScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Crema 1.25.0 · v27'), findsOneWidget);
    expect(find.text('Extraction profile'), findsOneWidget);
    expect(find.textContaining('main 2.00 g/s'), findsOneWidget);

    final row = find.byKey(const ValueKey('settings-profile-row'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.text('Save profile'), findsOneWidget);
    expect(find.text('Reset to defaults'), findsOneWidget);

    final plus = find.byKey(const ValueKey('profile-main-target-plus'));
    await tester.ensureVisible(plus);
    await tester.pumpAndSettle();
    await tester.tap(plus);
    await tester.pump();
    await tester.tap(plus);
    await tester.pump();

    final save = find.byKey(const ValueKey('profile-save'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(deps.brew.profile.mainExtraction.target, closeTo(2.10, 1e-9));
    expect(
      deps.prefs.getString('crema.extractionProfile'),
      contains('"target":2.1'),
    );
    expect(find.textContaining('main 2.10 g/s'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Reopen and reset to defaults.
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-reset')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('profile-save')));
    await tester.pumpAndSettle();
    expect(deps.brew.profile.mainExtraction.target, 2.0);
    expect(find.textContaining('main 2.00 g/s'), findsOneWidget);
  });

  testWidgets('live lab starts empty and reflects simulated demo samples', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    await tester.pumpWidget(_wrap(deps, const ExtractionLabScreen()));
    await tester.pump();
    expect(find.text('No samples yet'), findsOneWidget);
    expect(find.text('Graph builds as coffee lands'), findsOneWidget);
    expect(find.text('Waiting for scale data'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('pressure-unavailable-badge')),
      findsOneWidget,
    );

    // Demo mode starts streaming simulated samples right away.
    deps.scale.enableDemo();
    await deps.brew.start();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Simulated data'), findsOneWidget);
    expect(find.text('Demo scale · simulated'), findsOneWidget);
    expect(find.text('No samples yet'), findsNothing);

    await deps.brew.stop();
    await tester.pump(const Duration(milliseconds: 100));
    deps.brew.reset();
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('result opens the lab and history shows extraction insights', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    // History analytics with the seeded legacy curve-only shots.
    await tester.pumpWidget(_wrap(deps, Scaffold(body: HistoryScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Extraction insights'), findsOneWidget);
    expect(find.text('AVG PEAK FLOW'), findsOneWidget);
    expect(find.text('AVG PRE-INFUSION'), findsOneWidget);
    expect(find.text('AVG BREWING'), findsOneWidget);
    expect(find.text('PHASES ON TARGET'), findsOneWidget);
    expect(find.textContaining('No pressure sensor detected'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Result screen entry opens the saved-shot lab on a narrow phone.
    final shot = deps.repo.shots.first;
    await tester.pumpWidget(_wrap(deps, ResultScreen(shot: shot)));
    await tester.pumpAndSettle();
    final entry = find.byKey(const ValueKey('result-open-lab'));
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.text('Extraction Lab'), findsWidgets);
    expect(find.text('Simulated data'), findsOneWidget);
    expect(find.textContaining('no pressure sensor connected'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Unified multi-series graph on the legacy curve-only shot stays inside
    // the viewport without tab switching.
    expect(
      find.byKey(const ValueKey('extraction-graph-unified')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  test('new localization keys exist in Thai and English', () {
    final en = AppStrings(AppLanguage.en);
    final th = AppStrings(AppLanguage.th);
    expect(en.extractionLab, 'Extraction Lab');
    expect(th.extractionLab, isNot(en.extractionLab));
    expect(en.extractionGraph, 'EXTRACTION GRAPH');
    expect(th.extractionGraph, isNot(en.extractionGraph));
    expect(en.notConnected, 'Not Connected');
    expect(th.phaseName(ExtractionState.pressureBuildUp), isNotEmpty);
    expect(en.profileSummary(2.0, 10, 22), contains('2.00 g/s'));
  });
}
