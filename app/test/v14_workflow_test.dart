import 'package:crema/models/shot.dart';
import 'package:crema/screens/settings_screen.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/state/auto_shot_detector.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_fakes.dart';

class _Harness {
  _Harness(
    this.scale,
    this.repo,
    this.brew,
    this.prefs,
    this.watch,
    this.phaseWatch,
  );

  final ControllableScale scale;
  final ShotRepository repo;
  final BrewController brew;
  final SharedPreferences prefs;
  final FakeWatch watch;
  final FakeWatch phaseWatch;
  DateTime? _stamp;

  static Future<_Harness> create({
    Map<String, Object> initial = const {},
  }) async {
    SharedPreferences.setMockInitialValues(initial);
    final prefs = await SharedPreferences.getInstance();
    final scale = ControllableScale();
    final repo = ShotRepository(prefs);
    await repo.load();
    final watch = FakeWatch();
    final phaseWatch = FakeWatch();
    final brew = BrewController(
      scale: scale,
      repository: repo,
      prefs: prefs,
      watch: watch,
      phaseWatch: phaseWatch,
    );
    // Scenario tests drive readings explicitly; auto-finish is covered by the
    // dedicated flow tests so an empty gap never ends a run mid-assertion.
    brew.setAutoFinish(false);
    return _Harness(scale, repo, brew, prefs, watch, phaseWatch);
  }

  DateTime nextStamp() {
    final base = _stamp ?? DateTime.now();
    _stamp = base.add(const Duration(seconds: 1));
    return _stamp!;
  }

  Future<void> tickPhase(WidgetTester tester, Duration delta) async {
    phaseWatch.advance(delta);
    await tester.pump(const Duration(milliseconds: 60));
  }

  Future<void> armAndReachCountdown(WidgetTester tester) async {
    brew.arm();
    await tester.pump();
    expect(brew.isArmed, isTrue);
    await tickPhase(tester, const Duration(milliseconds: 700));
    expect(brew.isCountingDown, isTrue);
  }

  Future<void> armAndReachPreInfusion(WidgetTester tester) async {
    await armAndReachCountdown(tester);
    await tickPhase(tester, Duration(seconds: brew.countdownSeconds));
    expect(brew.isPreInfusing, isTrue);
  }

  /// Emits a sustained, realistic rise that confirms the first drip.
  Future<void> emitFirstDrip(
    WidgetTester tester, {
    double baseline = 40.0,
    double threshold = AutoShotDetector.defaultMinWeightDelta,
  }) async {
    scale.emit(baseline + 0.15, at: nextStamp());
    expect(brew.isPreInfusing, isTrue);
    final rise = (threshold + 0.1).clamp(0.4, 0.95);
    scale.emit(baseline + rise, at: nextStamp());
    await tester.pump();
    expect(brew.isExtracting, isTrue);
    expect(brew.isBrewing, isTrue);
  }
}

Future<void> _runClock(
  WidgetTester tester,
  _Harness h,
  Duration duration, {
  int steps = 10,
}) async {
  final step = Duration(microseconds: duration.inMicroseconds ~/ steps);
  for (var i = 0; i < steps; i++) {
    h.watch.advance(step);
    await tester.pump(step);
  }
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  group('Scenario A - full pull with A/B/C timing', () {
    testWidgets('ARMED -> COUNTDOWN -> PRE_INFUSION -> EXTRACTION -> COMPLETED',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      h.scale.emit(40.0, stable: true);
      final ph = <BrewPhase>[];
      h.brew.arm();
      await tester.pump();
      ph.add(h.brew.phase);
      expect(h.brew.phase, BrewPhase.armed);
      await h.tickPhase(tester, const Duration(milliseconds: 700));
      ph.add(h.brew.phase);
      await h.tickPhase(tester, Duration(seconds: h.brew.countdownSeconds));
      ph.add(h.brew.phase);
      expect(h.brew.totalElapsed, 0);

      // T0: pre-infusion starts. PRE-INFUSION runs; TOTAL stays 00:00.0.
      await _runClock(tester, h, const Duration(milliseconds: 1200), steps: 12);
      expect(h.brew.totalElapsed, 0);
      expect(h.brew.preInfusionElapsed, closeTo(1.2, 0.001));
      expect(h.brew.extractionElapsed, 0);

      // T1: first drip confirmed from scale readings.
      await h.emitFirstDrip(tester);
      ph.add(h.brew.phase);
      expect(h.brew.preInfusionElapsed, closeTo(1.2, 0.001));
      expect(h.brew.extractionElapsed, closeTo(0.0, 0.001));
      expect(h.brew.totalElapsed, closeTo(0.0, 0.001));

      // Extraction runs for 4 s: TOTAL = EXTRACTION = 4.0 s, PRE = 1.2 s.
      await _runClock(tester, h, const Duration(seconds: 4), steps: 40);
      h.scale.emit(52.0, at: h.nextStamp());
      expect(h.brew.preInfusionElapsed, closeTo(1.2, 0.001));
      expect(h.brew.totalElapsed, closeTo(4.0, 0.001));
      expect(h.brew.extractionElapsed, closeTo(4.0, 0.001));

      await h.brew.stop();
      await tester.pump();
      ph.add(h.brew.phase);

      expect(ph, [
        BrewPhase.armed,
        BrewPhase.countdown,
        BrewPhase.preInfusion,
        BrewPhase.extraction,
        BrewPhase.completed,
      ]);
      expect(h.brew.isCompleted, isTrue);
      expect(h.brew.isRunning, isFalse);
      expect(h.repo.shots.length, shotsBefore + 1);

      final shot = h.repo.shots.first;
      expect(shot.preInfusionSeconds, closeTo(1.2, 0.001));
      expect(shot.duration, closeTo(4.0, 0.001));
      expect(shot.totalDuration, closeTo(4.0, 0.001));
      expect(shot.yieldGrams, closeTo(12.0, 0.001));
      expect(shot.dose, 18);
      expect(shot.demo, isFalse);
      expect(shot.startedAt, isNotNull);
      expect(shot.firstDripAt, isNotNull);
      expect(shot.completedAt, isNotNull);
      expect(shot.completedAt!.isBefore(shot.firstDripAt!), isFalse);
      expect(shot.firstDripAt!.isBefore(shot.startedAt!), isFalse);
    });

    testWidgets('wall-clock timestamps survive JSON storage', (tester) async {
      final h = await _Harness.create()
          .then((h) async {
            h.scale.emit(40.0, stable: true);
            return h;
          });
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);

      await h.armAndReachPreInfusion(tester);
      await _runClock(tester, h, const Duration(milliseconds: 500), steps: 5);
      await h.emitFirstDrip(tester);
      await _runClock(tester, h, const Duration(seconds: 4), steps: 20);
      h.scale.emit(50.0, at: h.nextStamp());
      await h.brew.stop();
      await tester.pump();

      final saved = h.repo.shots.first;
      final restored = Shot.fromJson(saved.toJson());
      expect(restored.startedAt, saved.startedAt);
      expect(restored.firstDripAt, saved.firstDripAt);
      expect(restored.completedAt, saved.completedAt);
      expect(restored.totalDuration, closeTo(saved.totalDuration, 1e-9));
      expect(restored.preInfusionSeconds, saved.preInfusionSeconds);
    });
  });

  group('Scenario B - countdown 2/3/5 s does not run the shot timer', () {
    for (final choice in BrewController.countdownChoices) {
      testWidgets('countdown ${choice}s keeps total at zero until it ends',
          (tester) async {
        final h = await _Harness.create();
        addTearDown(h.brew.dispose);
        addTearDown(h.scale.dispose);
        h.brew.setCountdownSeconds(choice);
        h.brew.setAutoFinish(false);

        h.scale.emit(40.0, stable: true);
        await h.armAndReachCountdown(tester);
        expect(h.brew.totalElapsed, 0);
        expect(h.brew.preInfusionElapsed, 0);
        expect(h.brew.extractionElapsed, 0);
        // The shot clock is not even running during the countdown.
        h.watch.advance(const Duration(seconds: 30));
        expect(h.brew.totalElapsed, 0);

        await h.tickPhase(
          tester,
          Duration(milliseconds: choice * 1000 - 100),
        );
        expect(h.brew.isCountingDown, isTrue);
        expect(h.brew.countdownRemaining, closeTo(0.1, 0.001));
        expect(h.brew.totalElapsed, 0);

        await h.tickPhase(tester, const Duration(milliseconds: 100));
        expect(h.brew.phase, BrewPhase.preInfusion);
        expect(h.brew.totalElapsed, 0);
        h.brew.cancel();
        await tester.pump();
      });
    }

    testWidgets('countdown setting persists and rejects unsupported values',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      expect(h.brew.countdownSeconds, 3);
      expect(BrewController.countdownChoices, [2, 3, 5]);

      h.brew.setCountdownSeconds(5);
      expect(h.brew.countdownSeconds, 5);
      expect(h.prefs.getInt('crema.countdownSeconds'), 5);

      h.brew.setCountdownSeconds(9);
      expect(h.brew.countdownSeconds, 3);
      expect(h.prefs.getInt('crema.countdownSeconds'), 3);

      final restored = BrewController(
        scale: h.scale,
        repository: h.repo,
        prefs: h.prefs,
        phaseWatch: FakeWatch(),
      );
      addTearDown(restored.dispose);
      expect(restored.countdownSeconds, 3);

      h.prefs.setInt('crema.countdownSeconds', 2);
      final restored2 = BrewController(
        scale: h.scale,
        repository: h.repo,
        prefs: h.prefs,
        phaseWatch: FakeWatch(),
      );
      addTearDown(restored2.dispose);
      expect(restored2.countdownSeconds, 2);
    });
  });

  group('Scenario C - first drip comes from scale data only', () {
    testWidgets('configurable threshold 0.3 / 0.5 / 0.8 g gates B',
        (tester) async {
      for (final threshold in BrewController.firstDripChoices) {
        final h = await _Harness.create();
        addTearDown(h.brew.dispose);
        addTearDown(h.scale.dispose);
        h.brew.setFirstDripThreshold(threshold);
        expect(h.brew.firstDripThreshold, threshold);
        if (threshold != AutoShotDetector.defaultMinWeightDelta) {
          expect(h.prefs.getDouble('crema.firstDripThreshold'), threshold);
        }

        h.scale.emit(40.0, stable: true);
        await h.armAndReachPreInfusion(tester);
        final at = DateTime.now().add(const Duration(seconds: 1));

        // +0.25 g total: below every preset threshold.
        h.scale.emit(40.25, at: at.add(const Duration(seconds: 1)));
        await tester.pump();
        expect(h.brew.isPreInfusing, isTrue, reason: '$threshold g: +0.25');

        // +0.55 g total: triggers 0.3 and 0.5, not 0.8.
        h.scale.emit(40.55, at: at.add(const Duration(seconds: 2)));
        await tester.pump();
        if (threshold < 0.55) {
          expect(h.brew.isExtracting, isTrue, reason: '$threshold g: +0.55');
        } else {
          expect(h.brew.isPreInfusing, isTrue, reason: '$threshold g: +0.55');
          h.scale.emit(40.9, at: at.add(const Duration(seconds: 3)));
          await tester.pump();
          expect(h.brew.isExtracting, isTrue, reason: '$threshold g: +0.9');
        }
        expect(h.brew.phase, BrewPhase.extraction);
        h.brew.cancel();
        await tester.pump();
      }
    });

    testWidgets('sensor noise and jitter never confirm a first drip',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);

      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      final base = DateTime.now();
      for (var i = 1; i <= 100; i++) {
        final wobble = i.isEven ? 0.18 : 0.02;
        h.scale.emit(40.0 + wobble, at: base.add(Duration(milliseconds: i * 100)));
      }
      await tester.pump();
      expect(h.brew.phase, BrewPhase.preInfusion);
      expect(h.brew.isBrewing, isFalse);
      expect(h.brew.yieldGrams, 0);
      expect(h.repo.shots.where((s) => s.demo == false).length, 0);

      // A single impossible impulse (cup bump / tare) is rejected and
      // re-baselines instead of confirming a drip.
      h.scale.emit(45.0, at: base.add(const Duration(seconds: 10, milliseconds: 100)));
      await tester.pump();
      expect(h.brew.phase, BrewPhase.preInfusion);
      expect(h.brew.isPreInfusing, isTrue);
      h.brew.cancel();
      await tester.pump();
    });

    testWidgets('stable drift is absorbed as baseline movement', (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      h.brew.setFirstDripThreshold(0.5);

      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      final base = DateTime.now();
      // Small settled steps below the threshold shift the baseline each time.
      for (var i = 1; i <= 20; i++) {
        h.scale.emit(
          40.0 + i * 0.1,
          stable: true,
          at: base.add(Duration(seconds: i)),
        );
      }
      await tester.pump();
      expect(h.brew.phase, BrewPhase.preInfusion);
      expect(h.brew.isBrewing, isFalse);
      h.brew.cancel();
      await tester.pump();
    });

    testWidgets('without a connected scale Start does nothing and no data is faked',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      h.scale.setConnected(false);
      await tester.pump();

      h.brew.arm();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.idle);
      expect(h.brew.totalElapsed, 0);
      expect(h.brew.yieldGrams, 0);
      expect(h.brew.curve, isEmpty);
      expect(h.repo.shots, isNot(isEmpty)); // seeded history only

      h.scale.emit(12.0);
      await tester.pump();
      expect(h.brew.phase, BrewPhase.idle);
      expect(h.brew.yieldGrams, 0);
    });

    test('detector rejects spikes, gaps and resets rise on drops', () {
      final t0 = DateTime(2026, 1, 1, 8);
      final d = AutoShotDetector(minWeightDelta: 0.5);
      expect(d.update(0, at: t0, stable: true), isNull);
      // Rate spike re-baselines and does not trigger.
      expect(d.update(5.0, at: t0.add(const Duration(milliseconds: 100))), isNull);
      expect(d.baseline, 5.0);
      // A rise after the spike still needs a sustained confirmation.
      expect(d.update(5.2, at: t0.add(const Duration(seconds: 1))), isNull);
      expect(d.update(5.7, at: t0.add(const Duration(seconds: 2))), closeTo(5.0, 1e-9));

      // Long gap breaks the rising sequence.
      final d2 = AutoShotDetector();
      d2.update(0, at: t0, stable: true);
      expect(d2.update(0.3, at: t0.add(const Duration(seconds: 1))), isNull);
      expect(d2.update(0.6, at: t0.add(const Duration(seconds: 10))), isNull);
      expect(d2.risingReadings, 1);
      expect(d2.update(0.9, at: t0.add(const Duration(seconds: 11))), closeTo(0.0, 1e-9));

      // Drop below baseline (cup removed / tare) re-baselines.
      final d3 = AutoShotDetector();
      d3.update(40, at: t0, stable: true);
      d3.update(40.3, at: t0.add(const Duration(seconds: 1)));
      expect(d3.update(0, at: t0.add(const Duration(seconds: 2))), isNull);
      expect(d3.baseline, 0.0);
      expect(d3.update(0.2, at: t0.add(const Duration(seconds: 3))), isNull);
      expect(d3.update(0.6, at: t0.add(const Duration(seconds: 4))), closeTo(0.0, 1e-9));

      // Non-finite readings are ignored.
      expect(d3.update(double.nan, at: t0), isNull);
      expect(d3.update(double.infinity, at: t0), isNull);
    });
  });

  group('Scenario D - cancel during countdown', () {
    testWidgets('returns to idle, zeroes the timer and never saves a shot',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      h.scale.emit(40.0, stable: true);
      await h.armAndReachCountdown(tester);
      h.brew.cancel();
      await tester.pump();

      expect(h.brew.phase, BrewPhase.idle);
      expect(h.brew.isRunning, isFalse);
      expect(h.brew.totalElapsed, 0);
      expect(h.brew.curve, isEmpty);
      expect(h.repo.shots.length, shotsBefore);

      // Timers are gone: advancing clocks cannot revive the cancelled run.
      h.phaseWatch.advance(const Duration(seconds: 10));
      h.watch.advance(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 2));
      expect(h.brew.phase, BrewPhase.idle);
      expect(h.repo.shots.length, shotsBefore);
    });

    testWidgets('cancel during ARMED also returns to idle', (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      h.brew.arm();
      await tester.pump();
      expect(h.brew.isArmed, isTrue);
      h.brew.cancel();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.idle);
      h.phaseWatch.advance(const Duration(seconds: 10));
      await tester.pump(const Duration(milliseconds: 200));
      expect(h.brew.phase, BrewPhase.idle);
      expect(h.repo.shots.length, shotsBefore);
    });
  });

  group('Scenario E - cancel / STOP before first drip', () {
    testWidgets('cancel during pre-infusion discards the run', (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      await _runClock(tester, h, const Duration(seconds: 3), steps: 10);
      expect(h.brew.preInfusionElapsed, greaterThan(2.5));
      expect(h.brew.totalElapsed, 0);
      expect(h.brew.isPreInfusing, isTrue);

      h.brew.cancel();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.idle);
      expect(h.brew.totalElapsed, 0);
      expect(h.brew.yieldGrams, 0);
      expect(h.brew.curve, isEmpty);
      expect(h.brew.liveAnalysis.isEmpty, isTrue);
      expect(h.repo.shots.length, shotsBefore);

      await tester.pump(const Duration(seconds: 30));
      expect(h.brew.phase, BrewPhase.idle);
      expect(h.repo.shots.length, shotsBefore);
    });

    testWidgets('STOP during pre-infusion cancels and never saves',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      await _runClock(tester, h, const Duration(seconds: 2), steps: 5);
      await h.brew.stop();
      await tester.pump();

      expect(h.brew.phase, BrewPhase.idle);
      expect(h.brew.totalElapsed, 0);
      expect(h.brew.lastShot, isNull);
      expect(h.repo.shots.length, shotsBefore);
    });

    testWidgets('STOP during countdown cancels and never saves', (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      await h.armAndReachCountdown(tester);
      await h.brew.stop();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.idle);
      expect(h.repo.shots.length, shotsBefore);
    });
  });

  group('Scenario F - no first drip', () {
    testWidgets('flat scale keeps pre-infusion running without auto-saving',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      final base = DateTime.now();
      for (var i = 0; i < 20; i++) {
        h.watch.advance(const Duration(seconds: 1));
        h.scale.emit(40.0 + (i.isEven ? 0.02 : 0.0), at: base.add(Duration(seconds: i + 1)));
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(h.brew.phase, BrewPhase.preInfusion);
      expect(h.brew.isPreInfusing, isTrue);
      expect(h.brew.isBrewing, isFalse);
      expect(h.brew.totalElapsed, 0);
      expect(h.brew.extractionElapsed, 0);
      expect(h.brew.preInfusionElapsed, closeTo(20.0, 0.05));
      expect(h.brew.yieldGrams, 0);
      expect(h.brew.averageFlow, 0);
      expect(h.repo.shots.length, shotsBefore);

      h.brew.cancel();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.idle);
      expect(h.repo.shots.length, shotsBefore);
    });
  });

  group('Scenario G - scale disconnect', () {
    testWidgets('disconnect during countdown cancels and reports lost scale',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      await h.armAndReachCountdown(tester);
      h.scale.setConnected(false);
      await tester.pump();

      expect(h.brew.phase, BrewPhase.idle);
      expect(h.brew.scaleLost, isTrue);
      expect(h.repo.shots.length, shotsBefore);

      h.scale.setConnected(true);
      await tester.pump();
      expect(h.brew.scaleLost, isFalse);
    });

    testWidgets('disconnect during pre-infusion cancels with no saved shot',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      await _runClock(tester, h, const Duration(seconds: 1), steps: 5);
      h.scale.setConnected(false);
      await tester.pump();

      expect(h.brew.phase, BrewPhase.idle);
      expect(h.brew.scaleLost, isTrue);
      expect(h.brew.totalElapsed, 0);
      expect(h.repo.shots.length, shotsBefore);
    });

    testWidgets('disconnect during extraction pauses; resume waits for reconnect',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      await _runClock(tester, h, const Duration(seconds: 1), steps: 5);
      await h.emitFirstDrip(tester);
      await _runClock(tester, h, const Duration(milliseconds: 500), steps: 5);
      final yieldAtDrop = h.brew.yieldGrams;

      h.scale.setConnected(false);
      await tester.pump();
      expect(h.brew.phase, BrewPhase.extraction);
      expect(h.brew.isPaused, isTrue);
      expect(h.brew.scaleLost, isTrue);
      expect(h.brew.currentFlow, 0);
      final frozenTotal = h.brew.totalElapsed;

      // No data is invented while the scale is gone, and the clock is frozen.
      h.watch.advance(const Duration(seconds: 5));
      h.scale.emit(90.0);
      await tester.pump(const Duration(seconds: 1));
      expect(h.brew.totalElapsed, closeTo(frozenTotal, 0.001));
      expect(h.brew.yieldGrams, closeTo(yieldAtDrop, 0.001));

      // Resume is refused until the scale returns.
      h.brew.resume();
      await tester.pump();
      expect(h.brew.isPaused, isTrue);
      expect(h.brew.scaleLost, isTrue);

      h.scale.setConnected(true);
      await tester.pump();
      expect(h.brew.scaleLost, isFalse);
      expect(h.brew.isPaused, isTrue);
      h.brew.resume();
      await tester.pump();
      expect(h.brew.isPaused, isFalse);
      expect(h.brew.isBrewing, isTrue);

      await _runClock(tester, h, const Duration(seconds: 3), steps: 15);
      h.scale.emit(52.0, at: h.nextStamp());
      await h.brew.stop();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.completed);
      expect(h.repo.shots.length, shotsBefore + 1);
      final shot = h.repo.shots.first;
      expect(shot.preInfusionSeconds, closeTo(1.0, 0.001));
      // Paused gap is excluded; extraction & total are 0.5 s + 3.0 s = 3.5 s.
      expect(shot.duration, closeTo(3.5, 0.001));
      expect(shot.totalDuration, closeTo(3.5, 0.001));
    });
  });

  group('Scenario H - repeated taps, new shots and cancelled runs', () {
    testWidgets('repeated arm/start calls are ignored while a run is active',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      h.scale.emit(40.0, stable: true);
      h.brew.arm();
      await tester.pump();
      h.phaseWatch.advance(const Duration(milliseconds: 300));
      h.brew.arm();
      h.brew.arm();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.armed);
      expect(h.phaseWatch.elapsedMilliseconds, 300);

      await h.tickPhase(tester, const Duration(milliseconds: 400));
      expect(h.brew.isCountingDown, isTrue);
      h.brew.arm();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.countdown);

      await h.tickPhase(tester, Duration(seconds: h.brew.countdownSeconds));
      expect(h.brew.isPreInfusing, isTrue);
      h.brew.arm();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.preInfusion);

      await h.emitFirstDrip(tester);
      final yieldAtStart = h.brew.yieldGrams;
      h.brew.arm();
      h.brew.arm();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.extraction);
      expect(h.brew.yieldGrams, closeTo(yieldAtStart, 0.001));

      await _runClock(tester, h, const Duration(seconds: 4), steps: 20);
      h.scale.emit(52.0, at: h.nextStamp());
      await h.brew.stop();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.completed);
      expect(h.repo.shots.length, shotsBefore + 1);

      // Completed shots cannot be cancelled; a new shot starts clean.
      h.brew.cancel();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.completed);
      expect(h.repo.shots.length, shotsBefore + 1);
      h.brew.arm();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.armed);
      expect(h.repo.shots.length, shotsBefore + 1);
    });

    testWidgets('a new shot starts clean after a completed shot', (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      await h.emitFirstDrip(tester);
      await _runClock(tester, h, const Duration(seconds: 4), steps: 20);
      h.scale.emit(52.0, at: h.nextStamp());
      await h.brew.stop();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.completed);
      expect(h.repo.shots.length, shotsBefore + 1);

      // Second shot from completed goes through the full workflow again.
      h.scale.emit(40.0, stable: true);
      h.brew.arm();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.armed);
      expect(h.brew.lastShot, isNull);
      expect(h.brew.yieldGrams, 0);
      expect(h.brew.totalElapsed, 0);
      expect(h.brew.curve, isEmpty);

      await h.tickPhase(tester, const Duration(milliseconds: 700));
      expect(h.brew.isCountingDown, isTrue);
      h.brew.cancel();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.idle);
      expect(h.repo.shots.length, shotsBefore + 1);
    });
  });

  group('Scenario I - pause / resume extraction', () {
    testWidgets('pause freezes A/B/C clocks and resume continues the same shot',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);
      final shotsBefore = h.repo.shots.length;

      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      await _runClock(tester, h, const Duration(milliseconds: 1000), steps: 10);
      await h.emitFirstDrip(tester);
      await _runClock(tester, h, const Duration(milliseconds: 500), steps: 5);
      h.scale.emit(43.0, at: h.nextStamp());
      final yieldBeforePause = h.brew.yieldGrams;
      expect(h.brew.preInfusionElapsed, closeTo(1.0, 0.001));
      expect(h.brew.totalElapsed, closeTo(0.5, 0.001));
      expect(h.brew.extractionElapsed, closeTo(0.5, 0.001));

      h.brew.pause();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.extraction);
      expect(h.brew.isPaused, isTrue);
      expect(h.brew.isBrewing, isFalse);
      expect(h.brew.totalElapsed, closeTo(0.5, 0.001));
      expect(h.brew.extractionElapsed, closeTo(0.5, 0.001));

      h.watch.advance(const Duration(seconds: 8));
      h.scale.emit(46.0, at: h.nextStamp());
      await tester.pump(const Duration(seconds: 4));
      expect(h.brew.totalElapsed, closeTo(0.5, 0.001));
      expect(h.brew.yieldGrams, closeTo(yieldBeforePause, 0.001));
      expect(h.repo.shots.length, shotsBefore);

      h.brew.resume();
      await tester.pump();
      expect(h.brew.isPaused, isFalse);
      await _runClock(tester, h, const Duration(seconds: 2), steps: 10);
      h.scale.emit(50.0, at: h.nextStamp());
      expect(h.brew.totalElapsed, closeTo(2.5, 0.001));
      expect(h.brew.extractionElapsed, closeTo(2.5, 0.001));

      // Too little extraction time (< 3 s) is discarded, not saved.
      await h.brew.stop();
      await tester.pump();
      expect(h.brew.phase, BrewPhase.idle);
      expect(h.repo.shots.length, shotsBefore);

      // Pull a full shot and check the stored A/B/C split.
      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      await _runClock(tester, h, const Duration(milliseconds: 1200), steps: 12);
      await h.emitFirstDrip(tester);
      await _runClock(tester, h, const Duration(seconds: 2), steps: 10);
      h.brew.pause();
      await tester.pump();
      h.watch.advance(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));
      h.brew.resume();
      await tester.pump();
      await _runClock(tester, h, const Duration(seconds: 2), steps: 10);
      h.scale.emit(52.0, at: h.nextStamp());
      await h.brew.stop();
      await tester.pump();

      expect(h.brew.phase, BrewPhase.completed);
      expect(h.repo.shots.length, shotsBefore + 1);
      final shot = h.repo.shots.first;
      expect(shot.preInfusionSeconds, closeTo(1.2, 0.001));
      expect(shot.duration, closeTo(4.0, 0.001));
      expect(shot.totalDuration, closeTo(4.0, 0.001));
      expect(shot.startedAt, isNotNull);
      expect(shot.firstDripAt, isNotNull);
      expect(shot.completedAt, isNotNull);
    });
  });

  group('Settings UI', () {
    testWidgets('countdown 2/3/5 and first-drip threshold controls persist',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ScaleController>.value(value: h.scale),
            ChangeNotifierProvider<ShotRepository>.value(value: h.repo),
            ChangeNotifierProvider<BrewController>.value(value: h.brew),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: SettingsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final countdownRow = find.byKey(const ValueKey('settings-countdown-row'));
      await tester.ensureVisible(countdownRow);
      await tester.pumpAndSettle();
      expect(find.text('Shot Start Countdown'), findsOneWidget);
      expect(find.byKey(const ValueKey('countdown-option-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('countdown-option-3')), findsOneWidget);
      expect(find.byKey(const ValueKey('countdown-option-5')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('countdown-option-5')));
      await tester.pumpAndSettle();
      expect(h.brew.countdownSeconds, 5);
      expect(h.prefs.getInt('crema.countdownSeconds'), 5);

      final dripRow = find.byKey(const ValueKey('settings-first-drip-row'));
      await tester.ensureVisible(dripRow);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('first-drip-option-0.3')), findsOneWidget);
      expect(find.byKey(const ValueKey('first-drip-option-0.5')), findsOneWidget);
      expect(find.byKey(const ValueKey('first-drip-option-0.8')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('first-drip-option-0.8')));
      await tester.pumpAndSettle();
      expect(h.brew.firstDripThreshold, 0.8);
      expect(h.prefs.getDouble('crema.firstDripThreshold'), 0.8);

      final twoOption = find.byKey(const ValueKey('countdown-option-2'));
      await tester.ensureVisible(twoOption);
      await tester.pumpAndSettle();
      await tester.tap(twoOption);
      await tester.pumpAndSettle();
      expect(h.brew.countdownSeconds, 2);
      expect(tester.takeException(), isNull);
    });

    test('first-drip threshold is clamped and restored', () async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);

      expect(h.brew.firstDripThreshold, 0.5);
      h.brew.setFirstDripThreshold(99);
      expect(h.brew.firstDripThreshold, 2.0);
      h.brew.setFirstDripThreshold(0.01);
      expect(h.brew.firstDripThreshold, 0.2);
      h.brew.setFirstDripThreshold(0.8);

      final restored = BrewController(
        scale: h.scale,
        repository: h.repo,
        prefs: h.prefs,
        phaseWatch: FakeWatch(),
      );
      addTearDown(restored.dispose);
      expect(restored.firstDripThreshold, 0.8);
    });

    testWidgets('spec 7s pre-infusion + 25s extraction keeps TOTAL = 25s',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);

      // TEST 1: START -> 3s countdown -> PRE_INFUSION starts, TOTAL = 00:00.0
      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      expect(h.brew.phase, BrewPhase.preInfusion);
      expect(h.brew.preInfusionElapsed, 0);
      expect(h.brew.totalElapsed, 0);

      // TEST 2: 7 s pre-infusion with no first drip -> PRE=7.0, TOTAL=0.0
      await _runClock(tester, h, const Duration(seconds: 7), steps: 35);
      expect(h.brew.preInfusionElapsed, closeTo(7.0, 0.001));
      expect(h.brew.totalElapsed, 0);

      // TEST 3: Single noise reading never confirms first drip
      h.scale.emit(40.3, at: h.nextStamp());
      await tester.pump();
      expect(h.brew.phase, BrewPhase.preInfusion);
      expect(h.brew.totalElapsed, 0);

      // TEST 4: Sustained rising weight confirms First Drip; TOTAL starts at 0
      h.scale.emit(40.6, at: h.nextStamp());
      await tester.pump();
      expect(h.brew.phase, BrewPhase.extraction);
      expect(h.brew.preInfusionElapsed, closeTo(7.0, 0.001));
      expect(h.brew.totalElapsed, closeTo(0.0, 0.001));

      // TEST 5: 25 s after First Drip, STOP -> PRE=7, TOTAL=25, EXTRACTION=25
      await _runClock(tester, h, const Duration(seconds: 25), steps: 50);
      h.scale.emit(76.0, at: h.nextStamp());
      await h.brew.stop();
      await tester.pump();

      final shot = h.repo.shots.first;
      expect(shot.preInfusionSeconds, closeTo(7.0, 0.001));
      expect(shot.duration, closeTo(25.0, 0.001));
      expect(shot.totalDuration, closeTo(25.0, 0.001));
      expect(shot.countdownSeconds, 3);
    });

    testWidgets('averageFlow avoids first-drip spike and demo flag survives disconnect',
        (tester) async {
      final h = await _Harness.create();
      addTearDown(h.brew.dispose);
      addTearDown(h.scale.dispose);

      h.scale.emit(40.0, stable: true);
      await h.armAndReachPreInfusion(tester);
      await _runClock(tester, h, const Duration(milliseconds: 500), steps: 5);
      await h.emitFirstDrip(tester);
      // Immediately after B (extractionElapsed == 0.0 s), never spike.
      expect(h.brew.averageFlow, 0);
      await _runClock(tester, h, const Duration(milliseconds: 100), steps: 2);
      expect(h.brew.averageFlow, 0);

      await _runClock(tester, h, const Duration(milliseconds: 900), steps: 9);
      h.scale.emit(42.0, at: h.nextStamp());
      expect(h.brew.averageFlow, closeTo(2.0, 0.01));
      h.brew.cancel();
      await tester.pump();

      // Demo shot that loses demo mode mid-extraction is still flagged demo.
      final shotsBefore = h.repo.shots.length;
      final demoScaleWatch = FakeWatch();
      final demoBrewWatch = FakeWatch();
      final demoScale = ScaleController(demoWatch: demoScaleWatch);
      final demoBrew = BrewController(
        scale: demoScale,
        repository: h.repo,
        prefs: h.prefs,
        watch: demoBrewWatch,
        phaseWatch: h.phaseWatch,
      );
      addTearDown(demoBrew.dispose);
      addTearDown(demoScale.dispose);
      demoBrew.setAutoFinish(false);
      demoScale.enableDemo();
      await demoBrew.start();
      for (var i = 0; i < 40; i++) {
        demoScaleWatch.advance(const Duration(milliseconds: 100));
        demoBrewWatch.advance(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(demoBrew.yieldGrams, greaterThanOrEqualTo(1.0));
      demoScale.exitDemo();
      await tester.pump();
      expect(demoBrew.isPaused, isTrue);
      expect(demoBrew.scaleLost, isTrue);
      await demoBrew.stop();
      await tester.pump();
      expect(h.repo.shots.length, shotsBefore + 1);
      expect(h.repo.shots.first.demo, isTrue);
    });
  });
}
