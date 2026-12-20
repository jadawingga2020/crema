import 'package:crema/app.dart';
import 'package:crema/screens/connect_sheet.dart';
import 'package:crema/screens/result_screen.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/widgets/crema_logo.dart';
import 'package:crema/widgets/crema_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_fakes.dart';

class _UiHarness {
  _UiHarness(
    this.scale,
    this.repo,
    this.brew,
    this.scaleWatch,
    this.brewWatch,
    this.phaseWatch,
  );

  final ScaleController scale;
  final ShotRepository repo;
  final BrewController brew;
  final FakeWatch scaleWatch;
  final FakeWatch brewWatch;
  final FakeWatch phaseWatch;
}

Future<_UiHarness> _setUp() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final scaleWatch = FakeWatch();
  final brewWatch = FakeWatch();
  final phaseWatch = FakeWatch();
  final scale = ScaleController(demoWatch: scaleWatch);
  final repo = ShotRepository(prefs);
  await repo.load();
  final brew = BrewController(
    scale: scale,
    repository: repo,
    prefs: prefs,
    watch: brewWatch,
    phaseWatch: phaseWatch,
  );
  scale.enableDemo();
  brew.setAutoFinish(false);
  return _UiHarness(scale, repo, brew, scaleWatch, brewWatch, phaseWatch);
}

Widget _app(_UiHarness h) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ScaleController>.value(value: h.scale),
      ChangeNotifierProvider<ShotRepository>.value(value: h.repo),
      ChangeNotifierProvider<BrewController>.value(value: h.brew),
    ],
    child: const CremaApp(),
  );
}

void _setView(
  WidgetTester tester,
  Size size, {
  double top = 0,
  double bottom = 0,
}) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding(top: top, bottom: bottom);
  tester.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
}

void _resetView(WidgetTester tester) {
  tester.view.resetPhysicalSize();
  tester.view.resetDevicePixelRatio();
  tester.view.resetPadding();
  tester.view.resetViewPadding();
}

Future<void> _tickPhase(
  WidgetTester tester,
  _UiHarness h,
  Duration delta,
) async {
  h.phaseWatch.advance(delta);
  await tester.pump(const Duration(milliseconds: 60));
}

Future<void> _runDemoToExtraction(
  WidgetTester tester,
  _UiHarness h,
) async {
  for (var i = 0; i < 45 && !h.brew.isExtracting; i++) {
    h.scaleWatch.advance(const Duration(milliseconds: 100));
    h.brewWatch.advance(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(h.brew.isExtracting, isTrue);
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('S24 Ultra portrait: restored v13 UI runs full v16 shot workflow',
      (tester) async {
    const size = Size(412, 915);
    _setView(tester, size, top: 24, bottom: 16);
    addTearDown(() => _resetView(tester));

    final h = await _setUp();
    addTearDown(h.brew.dispose);
    addTearDown(h.scale.dispose);

    await tester.pumpWidget(_app(h));
    await tester.pumpAndSettle();

    // v13 UI landmarks: Crema logo, tall scene card, scrollable layout,
    // classic graph card with Lab link footer, and 3-tab nav bar.
    expect(find.byType(CremaLogo), findsOneWidget);
    expect(find.byKey(const ValueKey('brew-scroll')), findsOneWidget);
    expect(find.text('READY TO BREW'), findsOneWidget);
    expect(find.text('Live shot'), findsOneWidget);
    expect(find.text('Demo mode'), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const ValueKey('brew-scene'))).height,
      greaterThanOrEqualTo(232),
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-total-timer'))).data,
      '00:00.0',
    );
    expect(find.text('EXTRACTION GRAPH'), findsOneWidget);
    expect(find.byKey(const ValueKey('brew-open-lab')), findsOneWidget);
    expect(find.text('Tare'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Recipe'), findsOneWidget);
    expect(find.byType(CremaNavBar), findsOneWidget);
    expect(tester.takeException(), isNull);

    // ARMED (v16 smart workflow).
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(h.brew.isArmed, isTrue);
    expect(find.text('Preparing your shot...'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-total-timer'))).data,
      '00:00.0',
    );
    expect(tester.takeException(), isNull);

    // COUNTDOWN (3 s).
    await _tickPhase(tester, h, const Duration(milliseconds: 700));
    expect(h.brew.isCountingDown, isTrue);
    expect(find.text('Start your coffee machine'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-countdown'))).data,
      '3 s',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-total-timer'))).data,
      '00:00.0',
    );
    expect(tester.takeException(), isNull);

    // PRE_INFUSION: PRE-INFUSION metric counts up while TOTAL TIME stays 00:00.0.
    await _tickPhase(tester, h, const Duration(seconds: 3));
    expect(h.brew.isPreInfusing, isTrue);
    expect(find.text('Pre-infusion in progress'), findsOneWidget);
    expect(find.text('Waiting for first drip...'), findsOneWidget);
    expect(find.byKey(const ValueKey('brew-countdown')), findsNothing);
    // Scene badge + 5-column metric label both display PRE-INFUSION.
    expect(find.text('PRE-INFUSION'), findsNWidgets(2));
    final measurements = find.byKey(const ValueKey('brew-measurements'));
    final preInfusionMetric = find.byKey(const ValueKey('brew-preinfusion-metric'));
    expect(preInfusionMetric, findsOneWidget);
    final labelFinders = [
      find.descendant(of: measurements, matching: find.text('SCALE')),
      find.descendant(of: measurements, matching: find.text('PRE-INFUSION')),
      find.descendant(of: measurements, matching: find.text('YIELD')),
      find.descendant(of: measurements, matching: find.text('AVG FLOW')),
      find.descendant(of: measurements, matching: find.text('TARGET')),
    ];
    final labelRects = [for (final f in labelFinders) tester.getRect(f)];
    for (var i = 0; i < labelRects.length - 1; i++) {
      expect(labelRects[i].center.dx, lessThan(labelRects[i + 1].center.dx));
      expect(labelRects[i].center.dy, closeTo(labelRects[i + 1].center.dy, 2.0));
    }
    h.brewWatch.advance(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 110));
    expect(h.brew.preInfusionElapsed, closeTo(1.0, 0.01));
    expect(
      find.descendant(
        of: preInfusionMetric,
        matching: find.textContaining('00:01.0'),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-total-timer'))).data,
      '00:00.0',
    );
    expect(tester.takeException(), isNull);

    // EXTRACTION: first drip detected from the demo scale stream.
    await _runDemoToExtraction(tester, h);
    final frozenPreInfusion = h.brew.preInfusionElapsed;
    expect(frozenPreInfusion, greaterThan(1.0));
    h.scaleWatch.advance(const Duration(milliseconds: 500));
    h.brewWatch.advance(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 100));
    expect(h.brew.preInfusionElapsed, closeTo(frozenPreInfusion, 0.001));
    expect(h.brew.totalElapsed, closeTo(h.brew.extractionElapsed, 0.001));
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Scroll to graph and verify unified multi-series graph + pressure unavailable.
    final graph = find.byKey(const ValueKey('extraction-graph-unified'));
    await tester.ensureVisible(graph);
    await tester.pump(const Duration(milliseconds: 250));
    expect(graph, findsOneWidget);
    expect(find.byKey(const ValueKey('pressure-unavailable-badge')), findsOneWidget);
    expect(find.byKey(const ValueKey('graph-mode-compare')), findsNothing);
    expect(tester.takeException(), isNull);

    // Finish the demo shot and confirm Result screen opens cleanly.
    for (var i = 0; i < 32; i++) {
      h.scaleWatch.advance(const Duration(milliseconds: 100));
      h.brewWatch.advance(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await h.brew.stop();
    await tester.pumpAndSettle();
    expect(find.byType(ResultScreen), findsOneWidget);
    expect(find.text('Shot result'), findsOneWidget);
    expect(h.brew.isCompleted, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('multiple screen sizes and landscape render v13 UI without overflow',
      (tester) async {
    addTearDown(() => _resetView(tester));

    for (final size in const [
      Size(360, 640),
      Size(390, 844),
      Size(430, 932),
      Size(915, 412),
    ]) {
      _setView(tester, size, top: 16, bottom: 12);
      final h = await _setUp();
      await tester.pumpWidget(_app(h));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$size idle');
      expect(find.byKey(const ValueKey('brew-scene')), findsOneWidget);
      expect(find.byKey(const ValueKey('brew-preinfusion-metric')), findsOneWidget);
      expect(find.byKey(const ValueKey('brew-graph-card')), findsOneWidget);
      expect(find.byKey(const ValueKey('brew-dock')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      h.brew.dispose();
      h.scale.dispose();
    }
  });

  testWidgets('no scale: offline scale shows dash and Start opens connect sheet',
      (tester) async {
    _setView(tester, const Size(390, 844));
    addTearDown(() => _resetView(tester));

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final scale = ScaleController();
    final repo = ShotRepository(prefs);
    await repo.load();
    final brew = BrewController(
      scale: scale,
      repository: repo,
      prefs: prefs,
      phaseWatch: FakeWatch(),
    );
    addTearDown(brew.dispose);
    addTearDown(scale.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ScaleController>.value(value: scale),
          ChangeNotifierProvider<ShotRepository>.value(value: repo),
          ChangeNotifierProvider<BrewController>.value(value: brew),
        ],
        child: const CremaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No scale connected'), findsOneWidget);
    expect(
      find.textContaining('auto first-drip detection unavailable'),
      findsOneWidget,
    );
    expect(find.text('—'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-total-timer'))).data,
      '00:00.0',
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(brew.phase, BrewPhase.idle);
    expect(find.text('Connect scale'), findsWidgets);
    expect(tester.takeException(), isNull);

    Navigator.of(tester.element(find.byType(ConnectSheet))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('S24 Ultra with 3-button nav keeps nav bar above inset and Compare fits',
      (tester) async {
    const size = Size(412, 915);
    const navInset = 48.0;
    _setView(tester, size, top: 24, bottom: navInset);
    addTearDown(() => _resetView(tester));

    final h = await _setUp();
    addTearDown(h.brew.dispose);
    addTearDown(h.scale.dispose);

    await tester.pumpWidget(_app(h));
    await tester.pumpAndSettle();

    final navBar = tester.getRect(find.byType(CremaNavBar));
    expect(navBar.bottom, lessThanOrEqualTo(size.height));
    final navContainer = tester.getRect(
      find
          .descendant(
            of: find.byType(CremaNavBar),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(navContainer.bottom, lessThanOrEqualTo(size.height - navInset));

    final graph = find.byKey(const ValueKey('extraction-graph-unified'));
    await tester.ensureVisible(graph);
    await tester.pumpAndSettle();
    expect(graph, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
