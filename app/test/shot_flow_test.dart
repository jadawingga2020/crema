import 'dart:async';

import 'package:crema/app.dart';
import 'package:crema/models/scale_reading.dart';
import 'package:crema/models/shot.dart';
import 'package:crema/state/auto_shot_detector.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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

/// A connected scale we can drive directly, without Bluetooth.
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

  void emit(double grams, {bool stable = false, DateTime? at}) {
    _testGrams = grams;
    _testReadings.add(
      ScaleReading(
        grams: grams,
        stable: stable,
        timestamp: at ?? DateTime.now(),
        frame: 'test',
      ),
    );
  }

  @override
  void dispose() {
    _testReadings.close();
    super.dispose();
  }
}

typedef _Deps = ({
  _TestScale scale,
  ShotRepository repo,
  BrewController brew,
  _FakeWatch watch,
  _FakeWatch phaseWatch,
});

Future<_Deps> _setUp() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final scale = _TestScale();
  final repo = ShotRepository(prefs);
  await repo.load();
  final watch = _FakeWatch();
  final phaseWatch = _FakeWatch();
  final brew = BrewController(
    scale: scale,
    repository: repo,
    prefs: prefs,
    watch: watch,
    phaseWatch: phaseWatch,
  );
  return (
    scale: scale,
    repo: repo,
    brew: brew,
    watch: watch,
    phaseWatch: phaseWatch,
  );
}

/// Advances the preparation clock and lets the 50 ms phase ticker observe it.
Future<void> _tickPhase(
  WidgetTester tester,
  _Deps deps,
  Duration delta,
) async {
  deps.phaseWatch.advance(delta);
  await tester.pump(const Duration(milliseconds: 60));
}

/// Moves an armed controller through ARMED and COUNTDOWN into PRE_INFUSION.
Future<void> _reachPreInfusion(WidgetTester tester, _Deps deps) async {
  await _tickPhase(tester, deps, const Duration(milliseconds: 700));
  expect(deps.brew.isCountingDown, isTrue);
  await _tickPhase(
    tester,
    deps,
    Duration(seconds: deps.brew.countdownSeconds),
  );
  expect(deps.brew.isPreInfusing, isTrue);
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('tapping Start arms, counts down and starts the timer at A', (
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

    deps.scale.emit(42.0, stable: true);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ScaleController>.value(value: deps.scale),
          ChangeNotifierProvider<ShotRepository>.value(value: deps.repo),
          ChangeNotifierProvider<BrewController>.value(value: deps.brew),
        ],
        child: const CremaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start'));
    await tester.pump();

    // ARMED: preparation only, no shot timer, no invented machine feedback.
    expect(deps.brew.phase, BrewPhase.armed);
    expect(deps.brew.isArmed, isTrue);
    expect(deps.brew.isBrewing, isFalse);
    expect(find.text('Preparing your shot...'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-total-timer'))).data,
      '00:00.0',
    );

    // ARMED lasts a short prep moment before COUNTDOWN begins.
    await tester.pump(const Duration(seconds: 2));
    expect(deps.brew.totalElapsed, 0);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-total-timer'))).data,
      '00:00.0',
    );

    await _tickPhase(tester, deps, const Duration(milliseconds: 700));
    expect(deps.brew.phase, BrewPhase.countdown);
    expect(find.text('Start your coffee machine'), findsOneWidget);
    expect(find.text('Countdown only · the timer starts when it ends'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-countdown'))).data,
      '3 s',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-total-timer'))).data,
      '00:00.0',
    );

    await _tickPhase(tester, deps, const Duration(seconds: 1));
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-countdown'))).data,
      '2 s',
    );
    expect(deps.brew.totalElapsed, 0);

    // Countdown ends: T0 is now and PRE-INFUSION starts; TOTAL TIME stays 00:00.0.
    await _tickPhase(tester, deps, const Duration(seconds: 2));
    expect(deps.brew.phase, BrewPhase.preInfusion);
    expect(deps.brew.isPreInfusing, isTrue);
    expect(find.text('Pre-infusion in progress'), findsOneWidget);
    expect(find.text('Waiting for first drip...'), findsOneWidget);
    expect(find.byKey(const ValueKey('brew-countdown')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-total-timer'))).data,
      '00:00.0',
    );

    // During pre-infusion, PRE-INFUSION counts up while TOTAL TIME stays 00:00.0.
    deps.watch.advance(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 120));
    expect(deps.brew.preInfusionElapsed, closeTo(1.2, 0.001));
    expect(deps.brew.totalElapsed, 0);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-total-timer'))).data,
      '00:00.0',
    );
    expect(deps.brew.isBrewing, isFalse);

    // First drip is detected from real (test) scale readings only.
    final now = DateTime.now();
    deps.scale.emit(42.2, at: now.add(const Duration(seconds: 1)));
    deps.scale.emit(42.6, at: now.add(const Duration(seconds: 2)));
    await tester.pump();
    expect(deps.brew.phase, BrewPhase.extraction);
    expect(deps.brew.isBrewing, isTrue);
    expect(deps.brew.preInfusionElapsed, closeTo(1.2, 0.001));
    expect(deps.brew.totalElapsed, closeTo(0.0, 0.001));
    expect(find.text('Coffee is flowing'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);

    deps.watch.advance(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 120));
    expect(deps.brew.preInfusionElapsed, closeTo(1.2, 0.001));
    expect(deps.brew.totalElapsed, closeTo(1.0, 0.001));
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('brew-total-timer'))).data,
      '00:01.0',
    );

    await deps.brew.stop();
    await tester.pump();
  });

  testWidgets('idle scale use never starts a shot', (tester) async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    final before = deps.repo.shots.length;

    // Weighing beans or ingredients can rise exactly like espresso flow.
    // Without tapping Start it must stay a normal scale.
    deps.scale.emit(0);
    deps.scale.emit(0.1);
    deps.scale.emit(0.2);
    deps.scale.emit(0.3);
    deps.scale.emit(0.8);

    // A cup being placed and removed is also just normal weighing.
    deps.scale.emit(42.0);
    deps.scale.emit(42.4);
    deps.scale.emit(0.0);

    expect(deps.brew.phase, BrewPhase.idle);
    expect(deps.brew.isBrewing, isFalse);
    expect(deps.brew.curve, isEmpty);
    expect(deps.repo.shots.length, before);
  });

  testWidgets('arming enters the preparation phase and can be cancelled', (
    tester,
  ) async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    final before = deps.repo.shots.length;
    deps.scale.emit(42.0, stable: true);
    deps.brew.arm();
    expect(deps.brew.isArmed, isTrue);
    expect(deps.brew.phase, BrewPhase.armed);

    // A flat scale and cup noise are normal weighing, not a shot.
    final t0 = DateTime.now();
    deps.scale.emit(42.0, at: t0.add(const Duration(seconds: 1)));
    deps.scale.emit(41.9, at: t0.add(const Duration(seconds: 2)));
    expect(deps.brew.isArmed, isTrue);
    expect(deps.brew.isBrewing, isFalse);
    expect(deps.brew.curve, isEmpty);

    deps.brew.cancelArm();
    expect(deps.brew.isArmed, isFalse);
    expect(deps.brew.phase, BrewPhase.idle);
    expect(deps.repo.shots.length, before);
  });

  testWidgets('first coffee after countdown starts extraction automatically', (
    tester,
  ) async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    deps.scale.emit(42.0, stable: true);
    deps.brew.arm();
    await _reachPreInfusion(tester, deps);

    // Airy pre-infusion starts with tiny drops; the detector needs a
    // confirmed rise before extraction (and the B marker) begins.
    final t0 = DateTime.now();
    deps.scale.emit(42.1, at: t0.add(const Duration(seconds: 1)));
    expect(deps.brew.isBrewing, isFalse);
    expect(deps.brew.isPreInfusing, isTrue);

    deps.scale.emit(42.4, at: t0.add(const Duration(seconds: 2)));
    deps.scale.emit(42.6, at: t0.add(const Duration(seconds: 3)));
    expect(deps.brew.isBrewing, isTrue);
    expect(deps.brew.phase, BrewPhase.extraction);
    expect(deps.brew.yieldGrams, closeTo(0.6, 0.001));
    expect(deps.brew.preInfusionElapsed, closeTo(0.0, 0.001));

    deps.watch.advance(const Duration(seconds: 1));
    deps.scale.emit(43.0, at: t0.add(const Duration(seconds: 4)));
    expect(deps.brew.yieldGrams, closeTo(1.0, 0.001));
  });

  testWidgets('a cup placed after arming is not mistaken for a shot', (
    tester,
  ) async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    final before = deps.repo.shots.length;
    deps.brew.arm();
    await _reachPreInfusion(tester, deps);

    // 42 g in one second is cup placement, far faster than espresso.
    final t0 = DateTime.now();
    deps.scale.emit(42.0, at: t0.add(const Duration(seconds: 1)));
    deps.scale.emit(42.1, at: t0.add(const Duration(seconds: 2)));
    deps.scale.emit(42.2, at: t0.add(const Duration(seconds: 3)));
    expect(deps.brew.phase, BrewPhase.preInfusion);
    expect(deps.brew.isPreInfusing, isTrue);
    expect(deps.brew.isBrewing, isFalse);
    expect(deps.brew.yieldGrams, 0);
    expect(deps.repo.shots.length, before);
  });

  testWidgets('legacy start begins extraction from the current scale baseline', (
    tester,
  ) async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    // The cup is already on the scale when Start is pressed.
    deps.scale.emit(42.0);
    await deps.brew.start();
    expect(deps.brew.phase, BrewPhase.extraction);
    expect(deps.brew.isBrewing, isTrue);

    deps.watch.advance(const Duration(seconds: 1));
    deps.scale.emit(43.6);
    expect(deps.brew.yieldGrams, closeTo(1.6, 0.001));

    deps.brew.reset();
    await tester.pump();
    expect(deps.brew.phase, BrewPhase.idle);
  });

  testWidgets('flow stopping saves exactly one shot and completes', (
    tester,
  ) async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    final before = deps.repo.shots.length;
    await deps.brew.start();
    deps.watch.advance(const Duration(milliseconds: 200));
    deps.scale.emit(0.5);

    deps.watch.advance(const Duration(seconds: 5));
    deps.scale.emit(12.0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(deps.brew.isBrewing, isTrue);

    // No more coffee arrives. The auto-finish should stop the shot.
    await tester.pump(const Duration(seconds: 3, milliseconds: 200));
    await tester.pump();
    await tester.pump();

    expect(deps.brew.phase, BrewPhase.completed);
    expect(deps.repo.shots.length, before + 1);
    expect(deps.repo.shots.first.yieldGrams, closeTo(12.0, 0.001));
    expect(deps.repo.shots.first.duration, closeTo(5.2, 0.2));
  });

  testWidgets('auto finish can be disabled', (tester) async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    deps.brew.setAutoFinish(false);
    await deps.brew.start();
    deps.watch.advance(const Duration(milliseconds: 200));
    deps.scale.emit(0.5);

    deps.watch.advance(const Duration(seconds: 5));
    deps.scale.emit(12.0);
    await tester.pump(const Duration(seconds: 4));

    expect(deps.brew.isBrewing, isTrue);

    await deps.brew.stop();
    await tester.pump();
    expect(deps.brew.phase, BrewPhase.completed);
  });

  testWidgets('TOTAL TIME starts at confirmed first drip (T2 - T1)', (
    tester,
  ) async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    deps.scale.emit(42.0, stable: true);
    deps.brew.arm();
    await _reachPreInfusion(tester, deps);
    expect(deps.brew.totalElapsed, 0);

    // Pre-infusion runs for 1.5 s before the first drip (T1). TOTAL stays 0.
    deps.watch.advance(const Duration(milliseconds: 1500));
    expect(deps.brew.preInfusionElapsed, closeTo(1.5, 0.001));
    expect(deps.brew.totalElapsed, 0);
    final t0 = DateTime.now();
    deps.scale.emit(42.2, at: t0.add(const Duration(seconds: 1)));
    deps.scale.emit(42.6, at: t0.add(const Duration(seconds: 2)));
    expect(deps.brew.isBrewing, isTrue);
    expect(deps.brew.preInfusionElapsed, closeTo(1.5, 0.001));
    expect(deps.brew.extractionElapsed, closeTo(0.0, 0.001));
    expect(deps.brew.totalElapsed, closeTo(0.0, 0.001));

    // 4 s of extraction: pre-infusion stays 1.5 s, total & extraction = 4.0 s.
    deps.watch.advance(const Duration(seconds: 4));
    deps.scale.emit(54.0, at: t0.add(const Duration(seconds: 6)));
    expect(deps.brew.preInfusionElapsed, closeTo(1.5, 0.001));
    expect(deps.brew.totalElapsed, closeTo(4.0, 0.001));
    expect(deps.brew.extractionElapsed, closeTo(4.0, 0.001));

    await deps.brew.stop();
    expect(deps.brew.phase, BrewPhase.completed);
    final shot = deps.repo.shots.first;
    expect(shot.preInfusionSeconds, closeTo(1.5, 0.001));
    expect(shot.duration, closeTo(4.0, 0.001));
    expect(shot.totalDuration, closeTo(4.0, 0.001));
    expect(shot.countdownSeconds, 3);
    expect(shot.startedAt, isNotNull);
    expect(shot.firstDripAt, isNotNull);
    expect(shot.completedAt, isNotNull);
    expect(shot.firstDripAt!.isBefore(shot.startedAt!), isFalse);
    expect(shot.completedAt!.isBefore(shot.firstDripAt!), isFalse);
  });

  testWidgets('shots keep their pre-infusion wait through storage', (
    tester,
  ) async {
    final deps = await _setUp();
    addTearDown(deps.brew.dispose);
    addTearDown(deps.scale.dispose);

    deps.scale.emit(42.0, stable: true);
    deps.brew.arm();
    await _reachPreInfusion(tester, deps);
    deps.watch.advance(const Duration(seconds: 2));
    final t0 = DateTime.now();
    deps.scale.emit(42.2, at: t0.add(const Duration(seconds: 1)));
    deps.scale.emit(42.6, at: t0.add(const Duration(seconds: 2)));
    expect(deps.brew.isBrewing, isTrue);
    deps.watch.advance(const Duration(seconds: 4));
    deps.scale.emit(54.0);
    await deps.brew.stop();

    final saved = deps.repo.shots.first;
    final restored = Shot.fromJson(saved.toJson());
    expect(
      restored.preInfusionSeconds,
      closeTo(saved.preInfusionSeconds, 1e-6),
    );
    expect(restored.totalDuration, closeTo(saved.totalDuration, 1e-6));
    expect(restored.startedAt, isNotNull);
    expect(restored.firstDripAt, isNotNull);
    expect(restored.completedAt, isNotNull);
  });

  test('a paired scale is remembered and can be forgotten', () async {
    SharedPreferences.setMockInitialValues({
      'crema.boundScaleId': 'AA:BB:CC:DD:EE:FF',
      'crema.boundScaleName': 'ICOMON Coffee Scale',
    });
    final prefs = await SharedPreferences.getInstance();
    final scale = ScaleController(prefs: prefs);
    addTearDown(scale.dispose);

    expect(scale.hasBoundScale, isTrue);
    expect(scale.boundDeviceId, 'AA:BB:CC:DD:EE:FF');
    expect(scale.boundDeviceName, 'ICOMON Coffee Scale');

    await scale.forgetBoundScale(disconnect: false);
    expect(scale.hasBoundScale, isFalse);
    expect(scale.boundDeviceId, isNull);
    expect(prefs.getString('crema.boundScaleId'), isNull);
  });

  group('AutoShotDetector', () {
    test('cup placement is not flow', () {
      final detector = AutoShotDetector();
      final t0 = DateTime.now();
      expect(detector.update(0, at: t0), isNull);
      expect(
        detector.update(42, at: t0.add(const Duration(seconds: 1))),
        isNull,
      );
      expect(
        detector.update(42.1, at: t0.add(const Duration(seconds: 2))),
        isNull,
      );
    });

    test('a confirmed rise returns the weight before the first drops', () {
      final detector = AutoShotDetector();
      final t0 = DateTime.now();
      expect(detector.update(0, at: t0), isNull);
      expect(
        detector.update(0.3, at: t0.add(const Duration(seconds: 1))),
        isNull,
      );
      expect(
        detector.update(0.8, at: t0.add(const Duration(seconds: 2))),
        closeTo(0, 0.001),
      );
    });
  });
}
