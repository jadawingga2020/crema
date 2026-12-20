import 'package:crema/app.dart';
import 'package:crema/screens/result_screen.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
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

typedef _Deps = ({
  ScaleController scale,
  ShotRepository repo,
  BrewController brew,
  _FakeWatch scaleWatch,
  _FakeWatch brewWatch,
  _FakeWatch phaseWatch,
});

Future<_Deps> _setUp() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final scaleWatch = _FakeWatch();
  final brewWatch = _FakeWatch();
  final phaseWatch = _FakeWatch();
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
  return (
    scale: scale,
    repo: repo,
    brew: brew,
    scaleWatch: scaleWatch,
    brewWatch: brewWatch,
    phaseWatch: phaseWatch,
  );
}

/// Moves an armed controller through ARMED and COUNTDOWN into PRE_INFUSION.
Future<void> _finishCountdown(WidgetTester tester, _Deps deps) async {
  deps.phaseWatch.advance(const Duration(milliseconds: 700));
  await tester.pump(const Duration(milliseconds: 60));
  expect(deps.brew.isCountingDown, isTrue);
  deps.phaseWatch.advance(Duration(seconds: deps.brew.countdownSeconds));
  await tester.pump(const Duration(milliseconds: 60));
  expect(deps.brew.isPreInfusing, isTrue);
}

/// Advances the demo scale and brew clocks until the first drip is detected.
Future<void> _runDemoToExtraction(WidgetTester tester, _Deps deps) async {
  for (var i = 0; i < 40 && !deps.brew.isExtracting; i++) {
    deps.scaleWatch.advance(const Duration(milliseconds: 100));
    deps.brewWatch.advance(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(deps.brew.isExtracting, isTrue);
}

Widget _wrap(_Deps deps, {required Widget child}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ScaleController>.value(value: deps.scale),
      ChangeNotifierProvider<ShotRepository>.value(value: deps.repo),
      ChangeNotifierProvider<BrewController>.value(value: deps.brew),
    ],
    child: child,
  );
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('root shell renders and switches between tabs', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp();
    await tester.pumpWidget(_wrap(deps, child: const CremaApp()));
    await tester.pumpAndSettle();

    expect(find.text('No scale connected'), findsOneWidget);
    expect(find.text('SCALE'), findsOneWidget);
    expect(find.text('AVG FLOW'), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.lineChart));
    await tester.pumpAndSettle();
    expect(find.text('History'), findsWidgets);
    expect(find.text('Trend'), findsOneWidget);
    expect(find.text('RECENT SHOTS'), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.slidersHorizontal));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Default recipe'), findsOneWidget);
    expect(find.text('Auto stop when flow ends'), findsOneWidget);

    await tester.tap(find.text('Default recipe'));
    await tester.pumpAndSettle();
    expect(find.text('Update recipe'), findsOneWidget);
    await tester.tap(find.text('Update recipe'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(LucideIcons.coffee).last);
    await tester.pumpAndSettle();
    expect(find.text('No scale connected'), findsOneWidget);
  });

  testWidgets('demo mode can arm and disarm a shot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp();
    deps.scale.enableDemo();

    await tester.pumpWidget(_wrap(deps, child: const CremaApp()));
    await tester.pumpAndSettle();

    expect(find.text('Demo mode'), findsOneWidget);

    await tester.ensureVisible(find.byIcon(Icons.play_arrow_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(deps.brew.isArmed, isTrue);
    expect(deps.brew.isBrewing, isFalse);
    expect(find.text('Preparing your shot...'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    // Cancel during preparation returns to idle without saving a shot.
    final shotsBefore = deps.repo.shots.length;
    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(deps.brew.isArmed, isFalse);
    expect(deps.brew.phase, BrewPhase.idle);
    expect(deps.repo.shots.length, shotsBefore);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Demo mode'), findsOneWidget);
  });

  testWidgets('home shows the extraction lab graph instead of the shot curve', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp();
    deps.scale.enableDemo();

    await tester.pumpWidget(_wrap(deps, child: const CremaApp()));
    await tester.pumpAndSettle();

    // The home graph is the unified real-time multi-series graph showing
    // Weight, Flow, optional real Pressure and Target Range together.
    expect(find.text('EXTRACTION GRAPH'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('extraction-graph-unified')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('pressure-unavailable-badge')), findsOneWidget);
    expect(find.byKey(const ValueKey('brew-open-lab')), findsOneWidget);
    expect(find.byKey(const ValueKey('graph-mode-compare')), findsNothing);

    await tester.ensureVisible(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump(const Duration(milliseconds: 800));
    expect(
      find.byKey(const ValueKey('extraction-graph-unified')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await deps.brew.stop();
    await tester.pump(const Duration(milliseconds: 200));
    deps.brew.reset();
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('brew screen fits a narrow phone while extracting', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp();
    deps.scale.enableDemo();
    final shotsBefore = deps.repo.shots.length;

    await tester.pumpWidget(_wrap(deps, child: const CremaApp()));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    await _finishCountdown(tester, deps);
    await _runDemoToExtraction(tester, deps);
    expect(tester.takeException(), isNull);

    // Let the demo pour for a few seconds, then stop and complete the shot.
    for (var i = 0; i < 30; i++) {
      deps.scaleWatch.advance(const Duration(milliseconds: 100));
      deps.brewWatch.advance(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    await deps.brew.stop();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(deps.brew.phase, BrewPhase.completed);
    expect(deps.repo.shots.length, shotsBefore + 1);
    expect(find.text('Shot result'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('result screen renders a logged shot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final deps = await _setUp();
    final shot = deps.repo.shots.first;

    await tester.pumpWidget(
      _wrap(
        deps,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: ResultScreen(shot: shot),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Shot result'), findsOneWidget);
    expect(find.text('DOSE'), findsOneWidget);
    expect(find.text('YIELD'), findsOneWidget);
    expect(find.text('Crema & taste'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Done'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);
  });
}
