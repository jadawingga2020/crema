import 'package:crema/app.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/widgets/espresso/espresso_animation_state.dart';
import 'package:crema/widgets/espresso/espresso_extraction_animation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Deterministic stopwatch so timer/pause behavior can be tested without
/// waiting for real seconds to pass.
class FakeStopwatch implements Stopwatch {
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
  FakeStopwatch scaleWatch,
  FakeStopwatch brewWatch,
});

Future<_Deps> _setUp() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final scaleWatch = FakeStopwatch();
  final brewWatch = FakeStopwatch();
  final scale = ScaleController(demoWatch: scaleWatch);
  final repo = ShotRepository(prefs);
  await repo.load();
  final brew = BrewController(
    scale: scale,
    repository: repo,
    prefs: prefs,
    watch: brewWatch,
  );
  return (
    scale: scale,
    repo: repo,
    brew: brew,
    scaleWatch: scaleWatch,
    brewWatch: brewWatch,
  );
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

/// Advances both the shot clock and the demo scale clock, then lets the 10 Hz
/// demo timer produce readings.
Future<void> _advance(
  WidgetTester tester,
  _Deps deps,
  Duration duration, {
  int ticks = 1,
}) async {
  final step = Duration(
    microseconds: (duration.inMicroseconds / ticks).round(),
  );
  for (var i = 0; i < ticks; i++) {
    deps.scaleWatch.advance(step);
    deps.brewWatch.advance(step);
    await tester.pump(step);
    await tester.pump();
  }
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('pause freezes timer and weight, resume continues the same shot',
      (tester) async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    deps.scale.enableDemo();
    await deps.brew.start();
    expect(deps.brew.phase, BrewPhase.extraction);

    // Spend enough (simulated) time extracting to see weight accumulate.
    await _advance(
      tester,
      deps,
      const Duration(milliseconds: 3500),
      ticks: 35,
    );

    final elapsedBefore = deps.brew.elapsed;
    final yieldBefore = deps.brew.yieldGrams;
    expect(elapsedBefore, closeTo(3.5, 0.01));
    expect(yieldBefore, greaterThan(0));

    deps.brew.pause();
    await tester.pump();
    expect(deps.brew.phase, BrewPhase.extraction);
    expect(deps.brew.isPaused, isTrue);
    expect(deps.brew.isBrewing, isFalse);
    expect(deps.brew.currentFlow, 0);

    final pausedElapsed = deps.brew.elapsed;
    final pausedYield = deps.brew.yieldGrams;
    final shotsBefore = deps.repo.shots.length;

    // Time and simulated coffee must not move while paused, and pausing alone
    // must never create a Shot.
    deps.scaleWatch.advance(const Duration(seconds: 8));
    deps.brewWatch.advance(const Duration(seconds: 8));
    await tester.pump(const Duration(seconds: 8));
    expect(deps.brew.elapsed, closeTo(pausedElapsed, 0.001));
    expect(deps.brew.yieldGrams, closeTo(pausedYield, 0.001));
    expect(deps.repo.shots.length, shotsBefore);

    deps.brew.resume();
    await tester.pump();
    expect(deps.brew.phase, BrewPhase.extraction);
    expect(deps.brew.isPaused, isFalse);

    await _advance(
      tester,
      deps,
      const Duration(milliseconds: 1500),
      ticks: 15,
    );
    expect(deps.brew.elapsed, greaterThan(pausedElapsed));
    expect(deps.brew.yieldGrams, greaterThan(pausedYield));
    expect(deps.repo.shots.length, shotsBefore);

    deps.brew.reset();
    await tester.pump();
    expect(deps.brew.phase, BrewPhase.idle);
    expect(deps.brew.elapsed, 0);
    expect(deps.brew.yieldGrams, 0);
    expect(deps.brew.curve, isEmpty);
  });

  testWidgets('stopping a synced demo shot records exactly one demo shot',
      (tester) async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    final shotsBefore = deps.repo.shots.length;
    deps.scale.enableDemo();
    await deps.brew.start();

    // Move the simulated clock past pre-infusion, then let enough ticks emit
    // weight to clear the 1 g / 3 s recording threshold.
    await _advance(
      tester,
      deps,
      const Duration(seconds: 5),
      ticks: 50,
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
    }

    expect(deps.brew.yieldGrams, greaterThanOrEqualTo(1.0));
    expect(deps.brew.elapsed, greaterThanOrEqualTo(3.0));

    await deps.brew.stop();
    await tester.pump();

    expect(deps.brew.phase, BrewPhase.completed);
    expect(deps.repo.shots.length, shotsBefore + 1);
    final shot = deps.repo.shots.first;
    expect(shot.demo, isTrue);
    expect(shot.yieldGrams, greaterThanOrEqualTo(1.0));
    expect(shot.duration, greaterThanOrEqualTo(3.0));
  });

  testWidgets('animation states render badges and settle without errors',
      (tester) async {
    final state = ValueNotifier(EspressoAnimationState.idle);
    final progress = ValueNotifier(0.0);
    final flow = ValueNotifier(0.0);
    final grams = ValueNotifier(0.0);
    final paused = ValueNotifier(false);
    addTearDown(state.dispose);
    addTearDown(progress.dispose);
    addTearDown(flow.dispose);
    addTearDown(grams.dispose);
    addTearDown(paused.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              height: 360,
              child: AnimatedBuilder(
                animation:
                    Listenable.merge([state, progress, flow, grams, paused]),
                builder: (context, _) => EspressoExtractionAnimation(
                  state: state.value,
                  progress: progress.value,
                  flow: flow.value,
                  yieldGrams: grams.value,
                  paused: paused.value,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('READY TO BREW'), findsOneWidget);

    state.value = EspressoAnimationState.preInfusion;
    progress.value = 0.04;
    grams.value = 0.5;
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('PRE-INFUSION'), findsOneWidget);

    state.value = EspressoAnimationState.extracting;
    progress.value = 0.02;
    flow.value = 0.8;
    grams.value = 1.0;
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('EXTRACTING'), findsOneWidget);

    // Late extraction: a real stream plus a filled cup.
    progress.value = 0.55;
    flow.value = 2.1;
    grams.value = 12.0;
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('EXTRACTING'), findsOneWidget);

    paused.value = true;
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('PAUSED'), findsOneWidget);

    paused.value = false;
    state.value = EspressoAnimationState.complete;
    progress.value = 1;
    flow.value = 0;
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('SHOT COMPLETE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('live shot pause/resume controls and lifecycle stay in sync',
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
    deps.scale.enableDemo();

    await tester.pumpWidget(_wrap(deps, child: const CremaApp()));
    await tester.pumpAndSettle();

    await deps.brew.start();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.ensureVisible(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    expect(deps.brew.isPaused, isTrue);
    expect(find.text('Resume'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);

    await tester.ensureVisible(find.text('Resume'));
    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(deps.brew.isBrewing, isTrue);
    expect(find.text('Pause'), findsOneWidget);

    // A transient `inactive` (permission dialog, notification shade) keeps
    // auto-start and the running shot alive.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(deps.brew.isBrewing, isTrue);

    // A real trip to the background pauses the shot so the timer and scale
    // cannot drift apart; returning keeps it paused until the user resumes.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(deps.brew.isPaused, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(deps.brew.isPaused, isTrue);

    await deps.brew.stop();
    await tester.pump(const Duration(milliseconds: 200));
    expect(deps.brew.isBrewing, isFalse);
  });
}
