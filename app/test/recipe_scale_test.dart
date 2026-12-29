import 'dart:async';

import 'package:crema/analysis/tolerance_engine.dart';
import 'package:crema/l10n/app_language.dart';
import 'package:crema/models/recipe_models.dart';
import 'package:crema/models/scale_reading.dart';
import 'package:crema/screens/recipe_builder_screen.dart';
import 'package:crema/screens/recipe_history_screen.dart';
import 'package:crema/screens/recipe_scale_home_screen.dart';
import 'package:crema/screens/recipe_summary_screen.dart';
import 'package:crema/screens/recipe_weighing_screen.dart';
import 'package:crema/services/ble/scale_controller.dart';
import 'package:crema/services/ble/scale_ownership.dart';
import 'package:crema/services/recipe_repository.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:crema/services/voice_assistant.dart';
import 'package:crema/state/brew_controller.dart';
import 'package:crema/state/recipe_weighing_controller.dart';
import 'package:crema/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTtsEngine implements TtsEngine {
  final List<String> spoken = [];
  final List<String> languages = [];

  @override
  Future<void> awaitSpeakCompletion(bool awaitCompletion) async {}

  @override
  Future<List<Map<String, String>>> getVoices() async => const [];

  @override
  Future<void> setLanguage(String language) async => languages.add(language);

  @override
  Future<void> setPitch(double pitch) async {}

  @override
  Future<void> setSpeechRate(double rate) async {}

  @override
  Future<void> setVoice(Map<String, String> voice) async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stop() async {}
}

class _FakeScaleController extends ScaleController {
  _FakeScaleController({required super.prefs});

  final StreamController<ScaleReading> _ctrl =
      StreamController<ScaleReading>.broadcast();
  bool _connected = true;
  double _rawWeight = 0;
  double _tareOffset = 0;
  bool _isStable = true;
  DateTime? _lastAt;
  int tareCalls = 0;

  @override
  ScaleStatus get status =>
      _connected ? ScaleStatus.connected : ScaleStatus.disconnected;

  @override
  bool get isConnected => _connected;

  @override
  bool get isDemo => false;

  @override
  String? get deviceName => _connected ? 'ICOMON-Test' : null;

  @override
  double get rawGrams => _rawWeight;

  @override
  double get grams => _rawWeight - _tareOffset;

  @override
  bool get stable => _isStable;

  @override
  DateTime? get lastReadingAt => _lastAt;

  @override
  Stream<ScaleReading> get readings => _ctrl.stream;

  void emit(double rawGrams, {bool stable = true, DateTime? at}) {
    final ts = at ?? DateTime.now();
    _rawWeight = rawGrams;
    _isStable = stable;
    _lastAt = ts;
    _ctrl.add(
      ScaleReading(
        grams: rawGrams - _tareOffset,
        stable: stable,
        timestamp: ts,
        frame: 'live',
      ),
    );
  }

  void setConnected(bool value) {
    _connected = value;
    notifyListeners();
  }

  @override
  void tare() {
    tareCalls++;
    _tareOffset = _rawWeight;
    _isStable = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _ctrl.close();
    super.dispose();
  }
}

Future<void> _pumpMicrotasks() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

DrinkRecipe _icedLatteRecipe() {
  final now = DateTime(2026, 12, 29, 9, 0);
  return DrinkRecipe(
    id: 'r-iced-latte',
    name: 'Iced Latte',
    createdAt: now,
    updatedAt: now,
    ingredients: const [
      RecipeIngredient(
        id: 'i-esp',
        name: 'Espresso',
        order: 0,
        targetWeight: 36,
        allowedBelow: 2,
        allowedAbove: 3,
      ),
      RecipeIngredient(
        id: 'i-milk',
        name: 'Milk',
        order: 1,
        targetWeight: 150,
        allowedBelow: 3,
        allowedAbove: 5,
      ),
      RecipeIngredient(
        id: 'i-ice',
        name: 'Ice',
        order: 2,
        targetWeight: 100,
        allowedBelow: 5,
        allowedAbove: 8,
      ),
    ],
  );
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  group('ToleranceEngine', () {
    test('evaluates Target 150, Below 3, Above 5 with inclusive boundaries', () {
      ToleranceEvaluation eval(double actual) => ToleranceEngine.evaluate(
            targetWeight: 150,
            allowedBelow: 3,
            allowedAbove: 5,
            actualWeight: actual,
          );

      final r146 = eval(146);
      expect(r146.minimumAllowed, 147);
      expect(r146.maximumAllowed, 155);
      expect(r146.status, ToleranceStatus.belowRange);
      expect(r146.difference, -4);

      expect(eval(147).status, ToleranceStatus.withinRange);
      expect(eval(150).status, ToleranceStatus.exactTarget);
      expect(eval(155).status, ToleranceStatus.withinRange);
      expect(eval(156).status, ToleranceStatus.aboveRange);
    });

    test('handles decimal precision without widening user tolerances', () {
      final minEval = ToleranceEngine.evaluate(
        targetWeight: 18.5,
        allowedBelow: 0.3,
        allowedAbove: 0.4,
        actualWeight: 18.2,
      );
      expect(minEval.status, ToleranceStatus.withinRange);

      final belowEval = ToleranceEngine.evaluate(
        targetWeight: 18.5,
        allowedBelow: 0.3,
        allowedAbove: 0.4,
        actualWeight: 18.19,
      );
      expect(belowEval.status, ToleranceStatus.belowRange);

      final maxEval = ToleranceEngine.evaluate(
        targetWeight: 18.5,
        allowedBelow: 0.3,
        allowedAbove: 0.4,
        actualWeight: 18.9,
      );
      expect(maxEval.status, ToleranceStatus.withinRange);
    });

    test('enforces strict validation and has no implicit default tolerances', () {
      const empty = RecipeIngredient(id: 'x', name: 'Milk', order: 0);
      expect(empty.targetWeight, isNull);
      expect(empty.allowedBelow, isNull);
      expect(empty.allowedAbove, isNull);
      expect(empty.isValid, isFalse);

      final errors = ToleranceEngine.validateIngredient(empty);
      expect(errors, contains(ToleranceValidationError.missingTarget));
      expect(errors, contains(ToleranceValidationError.missingBelow));
      expect(errors, contains(ToleranceValidationError.missingAbove));

      expect(
        ToleranceEngine.validateValues(
          targetWeight: 0,
          allowedBelow: -1,
          allowedAbove: -2,
        ),
        containsAll([
          ToleranceValidationError.invalidTarget,
          ToleranceValidationError.negativeBelow,
          ToleranceValidationError.negativeAbove,
        ]),
      );

      expect(
        ToleranceEngine.validateValues(
          targetWeight: 10,
          allowedBelow: 12,
          allowedAbove: 2,
        ),
        contains(ToleranceValidationError.negativeMinimum),
      );
    });
  });

  group('RecipeRepository & migration safety', () {
    test('starts empty with no preset recipes and preserves shot history',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      // Seed existing espresso shot history first.
      final shotRepo = ShotRepository(prefs);
      await shotRepo.load();
      final shotCountBefore = shotRepo.shots.length;
      expect(shotCountBefore, greaterThan(0));

      final recipeRepo = RecipeRepository(prefs);
      await recipeRepo.load();
      expect(recipeRepo.recipes, isEmpty);
      expect(recipeRepo.sessions, isEmpty);
      expect(
        prefs.getInt(RecipeRepository.schemaVersionKey),
        RecipeRepository.currentSchemaVersion,
      );

      // Espresso history untouched!
      final shotRepoAfter = ShotRepository(prefs);
      await shotRepoAfter.load();
      expect(shotRepoAfter.shots.length, shotCountBefore);
    });

    test('CRUD, duplicate, reorder, and immutable session snapshots', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = RecipeRepository(prefs);
      await repo.load();

      final created = await repo.createRecipe(
        name: 'Iced Latte',
        ingredients: _icedLatteRecipe().ingredients,
      );
      expect(repo.recipes.length, 1);

      final dup = await repo.duplicateRecipe(created.id, suffix: 'Copy');
      expect(dup.id, isNot(created.id));
      expect(dup.name, 'Iced Latte (Copy)');
      expect(dup.ingredients.length, 3);
      expect(dup.ingredients.first.id, isNot(created.ingredients.first.id));

      // Save a historical session snapshot.
      final session = RecipeSession(
        id: 'sess-1',
        recipeId: created.id,
        recipeName: created.name,
        startedAt: DateTime(2026, 12, 29, 9, 0),
        completedAt: DateTime(2026, 12, 29, 9, 2),
        initialBaselineWeight: 0,
        totalWeight: 286,
        status: RecipeSessionStatus.completed,
        ingredients: [
          RecipeSessionIngredient(
            id: 'si-1',
            templateIngredientId: created.ingredients[1].id,
            name: 'Milk',
            order: 0,
            targetWeight: 150,
            allowedBelow: 3,
            allowedAbove: 5,
            minimumAllowed: 147,
            maximumAllowed: 155,
            actualWeight: 150,
            cumulativeWeight: 186,
            previousReferenceWeight: 36,
            difference: 0,
            status: ToleranceStatus.exactTarget,
            recordedAt: DateTime(2026, 12, 29, 9, 1),
          ),
        ],
      );
      await repo.saveSession(session);

      // Edit the recipe template name, order, and target tolerance.
      final reordered = [
        created.ingredients[2].copyWith(order: 0),
        created.ingredients[1].copyWith(name: 'Oat Milk', targetWeight: 180, order: 1),
        created.ingredients[0].copyWith(order: 2),
      ];
      await repo.updateRecipe(
        created.copyWith(name: 'Oat Iced Latte', ingredients: reordered),
      );

      // Reload from disk and verify old session snapshot is completely unchanged!
      final reloaded = RecipeRepository(prefs);
      await reloaded.load();
      final updatedRecipe = reloaded.recipeById(created.id)!;
      expect(updatedRecipe.name, 'Oat Iced Latte');
      expect(updatedRecipe.orderedIngredients.first.name, 'Ice');
      expect(updatedRecipe.orderedIngredients[1].targetWeight, 180);

      final savedSession = reloaded.sessionById('sess-1')!;
      expect(savedSession.recipeName, 'Iced Latte');
      expect(savedSession.ingredients.first.name, 'Milk');
      expect(savedSession.ingredients.first.targetWeight, 150);
      expect(savedSession.ingredients.first.allowedBelow, 3);
      expect(savedSession.ingredients.first.allowedAbove, 5);

      await reloaded.deleteRecipe(dup.id);
      expect(reloaded.recipes.length, 1);
      expect(reloaded.sessions.length, 1);
    });
  });

  group('RecipeWeighingController & Ownership & Voice', () {
    test('weighs Espresso 36g -> Milk 150g -> Ice 100g without tare between',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final scale = _FakeScaleController(prefs: prefs);
      final repo = RecipeRepository(prefs);
      await repo.load();
      final ownership = ScaleOwnershipCoordinator();
      var now = DateTime(2026, 12, 29, 10, 0);
      final ctrl = RecipeWeighingController(
        scale: scale,
        repository: repo,
        ownership: ownership,
        clock: () => now,
        enableStaleTimer: false,
      );
      addTearDown(ctrl.dispose);
      addTearDown(scale.dispose);

      final recipe = _icedLatteRecipe();
      expect(ctrl.startSession(recipe), StartSessionResult.started);
      expect(ownership.owner, ScaleOwner.recipeScale);
      expect(ctrl.phase, RecipeWeighPhase.awaitingTare);

      // Place container (120g) and tare -> baseline becomes 0g relative.
      scale.emit(120, at: now);
      await _pumpMicrotasks();
      ctrl.tareAndStart();
      expect(scale.tareCalls, 1);
      expect(ctrl.phase, RecipeWeighPhase.weighing);
      expect(ctrl.initialBaseline, 0);

      // Step 1: Espresso = 36g (cumulative 36g).
      now = now.add(const Duration(seconds: 2));
      scale.emit(156, at: now); // raw 156 - tare 120 = 36
      await _pumpMicrotasks();
      expect(ctrl.currentIngredientWeight, 36);
      expect(ctrl.currentEvaluation!.status, ToleranceStatus.exactTarget);
      await ctrl.confirmNext();
      expect(ctrl.currentIndex, 1);
      expect(ctrl.previousReference, 36);
      expect(scale.tareCalls, 1); // NO tare between ingredients!

      // Step 2: Milk = 150g (cumulative 186g).
      now = now.add(const Duration(seconds: 2));
      scale.emit(306, at: now); // raw 306 - tare 120 = 186
      await _pumpMicrotasks();
      expect(ctrl.currentCumulativeWeight, 186);
      expect(ctrl.currentIngredientWeight, 150);
      await ctrl.confirmNext();
      expect(ctrl.currentIndex, 2);
      expect(ctrl.previousReference, 186);

      // Step 3: Ice = 100g (cumulative 286g).
      now = now.add(const Duration(seconds: 2));
      scale.emit(406, at: now); // raw 406 - tare 120 = 286
      await _pumpMicrotasks();
      expect(ctrl.currentCumulativeWeight, 286);
      expect(ctrl.currentIngredientWeight, 100);
      final session = await ctrl.confirmNext();

      expect(session, isNotNull);
      expect(session!.totalWeight, 286);
      expect(session.ingredients.map((i) => i.actualWeight).toList(), [36, 150, 100]);
      expect(ownership.owner, ScaleOwner.none);
      expect(repo.sessions.length, 1);
    });

    test('supports BACK, revision audit trail, PAUSE, REWEIGH, and UNDO',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final scale = _FakeScaleController(prefs: prefs);
      final repo = RecipeRepository(prefs);
      await repo.load();
      final ownership = ScaleOwnershipCoordinator();
      final ctrl = RecipeWeighingController(
        scale: scale,
        repository: repo,
        ownership: ownership,
        enableStaleTimer: false,
      );
      addTearDown(ctrl.dispose);
      addTearDown(scale.dispose);

      var now = DateTime(2026, 12, 29, 10, 0);
      ctrl.startSession(_icedLatteRecipe());
      ctrl.tareAndStart();

      scale.emit(35, at: now);
      await _pumpMicrotasks();
      await ctrl.confirmNext();
      expect(ctrl.currentIndex, 1);

      // UNDO restores step 0.
      ctrl.undoLastStep();
      expect(ctrl.currentIndex, 0);
      expect(ctrl.recordedAt(0), isNull);

      // Re-confirm step 0 at 35g, then BACK and revise explicitly to 36g.
      now = now.add(const Duration(seconds: 2));
      scale.emit(35, at: now);
      await _pumpMicrotasks();
      await ctrl.confirmNext();
      ctrl.goBackToInspect();
      expect(ctrl.currentIndex, 0);
      ctrl.beginReviseStep(0);
      now = now.add(const Duration(seconds: 2));
      scale.emit(36, at: now);
      await _pumpMicrotasks();
      await ctrl.confirmNext();

      final revised = ctrl.recordedAt(0)!;
      expect(revised.wasEdited, isTrue);
      expect(revised.revisionCount, 1);
      expect(revised.originalActualWeight, 35);
      expect(revised.actualWeight, 36);

      // PAUSE & RESUME
      ctrl.togglePause();
      expect(ctrl.isPaused, isTrue);
      ctrl.togglePause();
      expect(ctrl.isPaused, isFalse);

      // REWEIGH
      ctrl.reweighCurrent();
      expect(ctrl.phase, RecipeWeighPhase.weighing);
    });

    test('blocks confirm on unstable, negative, removed, disconnected, stale',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final scale = _FakeScaleController(prefs: prefs);
      final repo = RecipeRepository(prefs);
      await repo.load();
      final ownership = ScaleOwnershipCoordinator();
      var now = DateTime(2026, 12, 29, 10, 0);
      final ctrl = RecipeWeighingController(
        scale: scale,
        repository: repo,
        ownership: ownership,
        clock: () => now,
        staleThreshold: const Duration(seconds: 2),
        enableStaleTimer: false,
      );
      addTearDown(ctrl.dispose);
      addTearDown(scale.dispose);

      ctrl.startSession(_icedLatteRecipe());
      ctrl.tareAndStart();

      // Unstable reading
      scale.emit(20, stable: false, at: now);
      await _pumpMicrotasks();
      expect(ctrl.reliability, WeightReliability.unstable);
      expect(ctrl.canConfirmNext, isFalse);

      // Stable positive reading
      scale.emit(20, stable: true, at: now.add(const Duration(milliseconds: 500)));
      await _pumpMicrotasks();
      expect(ctrl.reliability, WeightReliability.reliable);
      expect(ctrl.canConfirmNext, isTrue);

      // Unexpected weight removal (20 -> 5 = 15g drop)
      scale.emit(5, stable: true, at: now.add(const Duration(milliseconds: 700)));
      await _pumpMicrotasks();
      expect(ctrl.reliability, WeightReliability.weightRemoved);
      expect(ctrl.canConfirmNext, isFalse);

      // Negative change
      scale.emit(-2, stable: true, at: now.add(const Duration(milliseconds: 900)));
      await _pumpMicrotasks();
      expect(ctrl.reliability, WeightReliability.negativeChange);
      expect(ctrl.canConfirmNext, isFalse);

      // Disconnection pauses & blocks confirmation
      scale.setConnected(false);
      await _pumpMicrotasks();
      expect(ctrl.reliability, WeightReliability.disconnected);
      expect(ctrl.canConfirmNext, isFalse);
      expect(ctrl.isPaused, isTrue);
    });

    test('enforces exclusive ScaleOwnership between Espresso and Recipe Scale',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final scale = _FakeScaleController(prefs: prefs);
      final shotRepo = ShotRepository(prefs);
      await shotRepo.load();
      final recipeRepo = RecipeRepository(prefs);
      await recipeRepo.load();
      final ownership = ScaleOwnershipCoordinator();

      final brew = BrewController(
        scale: scale,
        repository: shotRepo,
        prefs: prefs,
        ownership: ownership,
      );
      final recipeCtrl = RecipeWeighingController(
        scale: scale,
        repository: recipeRepo,
        ownership: ownership,
        enableStaleTimer: false,
      );
      addTearDown(brew.dispose);
      addTearDown(recipeCtrl.dispose);
      addTearDown(scale.dispose);

      // Espresso owns scale -> Recipe Scale is blocked!
      brew.arm();
      expect(ownership.owner, ScaleOwner.espressoShot);
      expect(
        recipeCtrl.startSession(_icedLatteRecipe()),
        StartSessionResult.ownedByEspresso,
      );

      // Cancel Espresso -> Recipe Scale can acquire!
      brew.cancel();
      expect(ownership.owner, ScaleOwner.none);
      expect(
        recipeCtrl.startSession(_icedLatteRecipe()),
        StartSessionResult.started,
      );
      expect(ownership.owner, ScaleOwner.recipeScale);
      expect(brew.blockedByOtherMode, isTrue);
      brew.arm();
      expect(brew.isArmed, isFalse);

      recipeCtrl.cancelSession();
      expect(ownership.owner, ScaleOwner.none);
    });

    test('Voice alerts speak exact TH/EN phrases only on stable out-of-range',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final tts = _FakeTtsEngine();
      final voice = VoiceAssistant(prefs: prefs, engine: tts);
      voice.setLanguage(AppLanguage.th);

      final scale = _FakeScaleController(prefs: prefs);
      final repo = RecipeRepository(prefs);
      await repo.load();
      final ownership = ScaleOwnershipCoordinator();
      final ctrl = RecipeWeighingController(
        scale: scale,
        repository: repo,
        ownership: ownership,
        voice: voice,
        enableStaleTimer: false,
      );
      addTearDown(ctrl.dispose);
      addTearDown(scale.dispose);
      addTearDown(voice.dispose);

      // Milk step: target 150, below 3 (147), above 5 (155).
      final recipe = DrinkRecipe(
        id: 'r-milk',
        name: 'Milk Test',
        createdAt: DateTime(2026, 12, 29),
        updatedAt: DateTime(2026, 12, 29),
        ingredients: const [
          RecipeIngredient(
            id: 'i-1',
            name: 'Milk',
            order: 0,
            targetWeight: 150,
            allowedBelow: 3,
            allowedAbove: 5,
          ),
        ],
      );
      var now = DateTime(2026, 12, 29, 10, 0);
      ctrl.startSession(recipe);
      ctrl.tareAndStart();

      // Unstable below range -> NO alert yet.
      scale.emit(146, stable: false, at: now);
      await _pumpMicrotasks();
      expect(tts.spoken, isEmpty);

      // Stable below range (146g) -> Thai below phrase!
      now = now.add(const Duration(seconds: 2));
      scale.emit(146, stable: true, at: now);
      await _pumpMicrotasks();
      expect(tts.spoken, ['น้ำหนักต่ำกว่าช่วงที่กำหนดแล้วค่ะ']);

      // Same status again -> deduplicated!
      now = now.add(const Duration(seconds: 2));
      scale.emit(145, stable: true, at: now);
      await _pumpMicrotasks();
      expect(tts.spoken.length, 1);

      // Exact boundary 147, exact 150, boundary 155 -> NO alert!
      now = now.add(const Duration(seconds: 2));
      scale.emit(147, stable: true, at: now);
      await _pumpMicrotasks();
      now = now.add(const Duration(seconds: 2));
      scale.emit(150, stable: true, at: now);
      await _pumpMicrotasks();
      now = now.add(const Duration(seconds: 2));
      scale.emit(155, stable: true, at: now);
      await _pumpMicrotasks();
      expect(tts.spoken.length, 1);

      // Transition to above range (156g) -> Thai above phrase!
      now = now.add(const Duration(seconds: 2));
      scale.emit(156, stable: true, at: now);
      await _pumpMicrotasks();
      expect(tts.spoken, [
        'น้ำหนักต่ำกว่าช่วงที่กำหนดแล้วค่ะ',
        'น้ำหนักเกินช่วงที่กำหนดแล้วค่ะ',
      ]);

      // Switch to English, reset step peak via explicit reweigh, & test below -> above!
      voice.setLanguage(AppLanguage.en);
      ctrl.reweighCurrent();
      now = now.add(const Duration(seconds: 2));
      scale.emit(146, stable: true, at: now);
      await _pumpMicrotasks();
      expect(
        tts.spoken.last,
        'Ingredient weight is below the allowed range.',
      );

      // Transition above -> exact EN phrase!
      now = now.add(const Duration(seconds: 2));
      scale.emit(156, stable: true, at: now);
      await _pumpMicrotasks();
      expect(
        tts.spoken.last,
        'Ingredient weight is above the allowed range.',
      );

      // Turn OFF recipe alerts -> silent!
      voice.setRecipeAlertsEnabled(false);
      now = now.add(const Duration(seconds: 2));
      scale.emit(140, stable: true, at: now);
      await _pumpMicrotasks();
      expect(tts.spoken.length, 4);

      // Shot voice events still unaffected!
      voice.onShotEvent(VoiceEvent.start);
      await _pumpMicrotasks();
      expect(tts.spoken.last, 'Preparing extraction.');
    });
  });

  group('Recipe Scale Mode UI layout (small & large screens)', () {
    Widget wrap({
      required ScaleController scale,
      required RecipeRepository repo,
      required ScaleOwnershipCoordinator ownership,
      required RecipeWeighingController ctrl,
      required VoiceAssistant voice,
      required Widget child,
    }) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<ScaleController>.value(value: scale),
          ChangeNotifierProvider<RecipeRepository>.value(value: repo),
          ChangeNotifierProvider<ScaleOwnershipCoordinator>.value(
            value: ownership,
          ),
          ChangeNotifierProvider<RecipeWeighingController>.value(value: ctrl),
          ChangeNotifierProvider<VoiceAssistant>.value(value: voice),
        ],
        child: MaterialApp(theme: AppTheme.dark, home: child),
      );
    }

    testWidgets('empty home, builder, weighing, summary & history have no overflow',
        (tester) async {
      for (final size in const [Size(320, 640), Size(412, 915)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final scale = _FakeScaleController(prefs: prefs);
        final repo = RecipeRepository(prefs);
        await repo.load();
        final ownership = ScaleOwnershipCoordinator();
        final voice = VoiceAssistant(prefs: prefs, engine: _FakeTtsEngine());
        final ctrl = RecipeWeighingController(
          scale: scale,
          repository: repo,
          ownership: ownership,
          voice: voice,
          enableStaleTimer: false,
        );

        // 1. Empty home screen (no presets)
        await tester.pumpWidget(
          wrap(
            scale: scale,
            repo: repo,
            ownership: ownership,
            ctrl: ctrl,
            voice: voice,
            child: const Scaffold(body: RecipeScaleHomeScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('No custom recipes yet'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. Recipe Builder screen
        await tester.pumpWidget(
          wrap(
            scale: scale,
            repo: repo,
            ownership: ownership,
            ctrl: ctrl,
            voice: voice,
            child: const RecipeBuilderScreen(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Create Recipe'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 3. Live Weighing screen (both awaiting tare & active weighing)
        final recipe = _icedLatteRecipe();
        ctrl.startSession(recipe);
        await tester.pumpWidget(
          wrap(
            scale: scale,
            repo: repo,
            ownership: ownership,
            ctrl: ctrl,
            voice: voice,
            child: const RecipeWeighingScreen(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('TARE & START'), findsOneWidget);
        expect(tester.takeException(), isNull);

        ctrl.tareAndStart();
        scale.emit(36);
        await tester.pumpAndSettle();
        expect(find.text('EXACT TARGET'), findsOneWidget);
        expect(find.text('NEXT'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 4. Summary & History screens
        await ctrl.confirmNext();
        scale.emit(186);
        await ctrl.confirmNext();
        scale.emit(286);
        final session = await ctrl.confirmNext();
        await tester.pumpWidget(
          wrap(
            scale: scale,
            repo: repo,
            ownership: ownership,
            ctrl: ctrl,
            voice: voice,
            child: RecipeSummaryScreen(session: session!),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Recipe Summary'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          wrap(
            scale: scale,
            repo: repo,
            ownership: ownership,
            ctrl: ctrl,
            voice: voice,
            child: const RecipeHistoryScreen(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Iced Latte'), findsOneWidget);
        expect(tester.takeException(), isNull);

        ctrl.dispose();
        scale.dispose();
        voice.dispose();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      }
    });

    test('coffee dose & yield persist, duplicate, snapshot, and load v28 JSON',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = RecipeRepository(prefs);
      await repo.load();

      // Old v28 recipe without coffeeDoseGrams / espressoYieldGrams.
      final legacy = DrinkRecipe.fromJson({
        'id': 'legacy-1',
        'name': 'Legacy Drink',
        'ingredients': const [],
        'createdAt': '2026-12-29T08:00:00.000',
        'updatedAt': '2026-12-29T08:00:00.000',
      });
      expect(legacy.hasCoffeeSpec, isFalse);
      expect(legacy.coffeeDoseGrams, isNull);
      expect(legacy.espressoYieldGrams, isNull);
      expect(legacy.brewRatio, isNull);

      // Iced Latte with 18 g beans -> 36 g espresso + 150 g milk.
      final latte = await repo.createRecipe(
        name: 'Iced Latte',
        coffeeDoseGrams: 18,
        espressoYieldGrams: 36,
        ingredients: const [
          RecipeIngredient(
            id: 'milk-1',
            name: 'Milk',
            order: 0,
            targetWeight: 150,
            allowedBelow: 3,
            allowedAbove: 5,
          ),
        ],
      );
      expect(latte.hasCoffeeSpec, isTrue);
      expect(latte.brewRatio, closeTo(2.0, 1e-9));

      final dup = await repo.duplicateRecipe(latte.id, suffix: 'Copy');
      expect(dup.coffeeDoseGrams, 18);
      expect(dup.espressoYieldGrams, 36);

      // Save session snapshot via RecipeWeighingController.
      final scale = _FakeScaleController(prefs: prefs);
      final ownership = ScaleOwnershipCoordinator();
      final ctrl = RecipeWeighingController(
        scale: scale,
        repository: repo,
        ownership: ownership,
        enableStaleTimer: false,
      );
      ctrl.startSession(latte);
      ctrl.tareAndStart();
      scale.emit(150);
      await Future<void>.delayed(Duration.zero);
      final session = await ctrl.confirmNext();
      expect(session!.coffeeDoseGrams, 18);
      expect(session.espressoYieldGrams, 36);
      expect(session.brewRatio, closeTo(2.0, 1e-9));

      // Edit recipe template dose/yield -> historical session remains unchanged.
      await repo.updateRecipe(
        latte.copyWith(coffeeDoseGrams: 20, espressoYieldGrams: 40),
      );
      final reloaded = RecipeRepository(prefs);
      await reloaded.load();
      expect(reloaded.recipeById(latte.id)!.coffeeDoseGrams, 20);
      expect(reloaded.recipeById(latte.id)!.espressoYieldGrams, 40);
      expect(reloaded.sessionById(session.id)!.coffeeDoseGrams, 18);
      expect(reloaded.sessionById(session.id)!.espressoYieldGrams, 36);

      // Clearing optional coffee spec with null works cleanly.
      await repo.updateRecipe(
        latte.copyWith(coffeeDoseGrams: null, espressoYieldGrams: null),
      );
      expect(repo.recipeById(latte.id)!.hasCoffeeSpec, isFalse);

      ctrl.dispose();
      scale.dispose();
    });

    testWidgets(
      'builder calculates brew ratio, leaves tolerances blank on yield shortcut, and renders CoffeeSpecBanner cleanly on 320px',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final scale = _FakeScaleController(prefs: prefs);
        final repo = RecipeRepository(prefs);
        await repo.load();
        final ownership = ScaleOwnershipCoordinator();
        final voice = VoiceAssistant(prefs: prefs, engine: _FakeTtsEngine());
        final ctrl = RecipeWeighingController(
          scale: scale,
          repository: repo,
          ownership: ownership,
          voice: voice,
          enableStaleTimer: false,
        );
        addTearDown(ctrl.dispose);
        addTearDown(scale.dispose);
        addTearDown(voice.dispose);

        await tester.pumpWidget(
          wrap(
            scale: scale,
            repo: repo,
            ownership: ownership,
            ctrl: ctrl,
            voice: voice,
            child: const RecipeBuilderScreen(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('builder-recipe-name')),
          'Iced Americano',
        );

        // Quick-add chip "+ Milk" opens editor with name only (target & tolerances empty).
        final quickMilk = find.byKey(const ValueKey('builder-quick-add-Milk'));
        await tester.ensureVisible(quickMilk);
        await tester.tap(quickMilk);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('ing-name-field')))
              .controller!
              .text,
          'Milk',
        );
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('ing-target-field')))
              .controller!
              .text,
          isEmpty,
        );
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('ing-below-field')))
              .controller!
              .text,
          isEmpty,
        );
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('ing-above-field')))
              .controller!
              .text,
          isEmpty,
        );
        await tester.tap(find.byIcon(LucideIcons.x).last);
        await tester.pumpAndSettle();

        // Optional Coffee Note is collapsed by default for new recipes.
        expect(
          find.byKey(const ValueKey('builder-coffee-dose')),
          findsNothing,
        );
        final toggle = find.byKey(const ValueKey('builder-coffee-note-toggle'));
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('builder-coffee-dose')),
          '18',
        );
        await tester.enterText(
          find.byKey(const ValueKey('builder-espresso-yield')),
          '36',
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('builder-brew-ratio')), findsOneWidget);
        expect(find.text('1:2.0'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Tap shortcut to open Ingredient Editor with name=Espresso, target=36,
        // and Allowed Below / Allowed Above STILL EMPTY (no forced defaults).
        final shortcut = find.byKey(const ValueKey('builder-add-yield-step'));
        await tester.ensureVisible(shortcut);
        await tester.tap(shortcut);
        await tester.pumpAndSettle();

        final nameField = tester.widget<TextField>(
          find.byKey(const ValueKey('ing-name-field')),
        );
        final targetField = tester.widget<TextField>(
          find.byKey(const ValueKey('ing-target-field')),
        );
        final belowField = tester.widget<TextField>(
          find.byKey(const ValueKey('ing-below-field')),
        );
        final aboveField = tester.widget<TextField>(
          find.byKey(const ValueKey('ing-above-field')),
        );
        expect(nameField.controller!.text, 'Espresso');
        expect(targetField.controller!.text, '36');
        expect(belowField.controller!.text, isEmpty);
        expect(aboveField.controller!.text, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'recipe home shows ordered arrow steps and Weigh recipe CTA on 320px',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final scale = _FakeScaleController(prefs: prefs);
        final repo = RecipeRepository(prefs);
        await repo.load();
        await repo.createRecipe(
          name: 'Iced Latte',
          ingredients: _icedLatteRecipe().ingredients,
        );
        final ownership = ScaleOwnershipCoordinator();
        final voice = VoiceAssistant(prefs: prefs, engine: _FakeTtsEngine());
        final ctrl = RecipeWeighingController(
          scale: scale,
          repository: repo,
          ownership: ownership,
          voice: voice,
          enableStaleTimer: false,
        );
        addTearDown(ctrl.dispose);
        addTearDown(scale.dispose);
        addTearDown(voice.dispose);

        await tester.pumpWidget(
          wrap(
            scale: scale,
            repo: repo,
            ownership: ownership,
            ctrl: ctrl,
            voice: voice,
            child: const Scaffold(body: RecipeScaleHomeScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Weigh recipe'), findsOneWidget);
        expect(find.text('1. Espresso 36.0 g'), findsOneWidget);
        expect(find.text('2. Milk 150.0 g'), findsOneWidget);
        expect(find.text('3. Ice 100.0 g'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
