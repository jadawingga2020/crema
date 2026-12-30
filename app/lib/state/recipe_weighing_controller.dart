import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../analysis/tolerance_engine.dart';
import '../models/recipe_models.dart';
import '../models/scale_reading.dart';
import '../services/ble/scale_controller.dart';
import '../services/ble/scale_ownership.dart';
import '../services/recipe_repository.dart';
import '../services/voice_assistant.dart';

/// Lifecycle states of a sequential Recipe Scale Mode weighing session.
enum RecipeWeighPhase {
  idle,
  awaitingTare,
  weighing,
  paused,
  completed,
}

/// Real-time reliability state of the current scale reading.
enum WeightReliability {
  reliable,
  unstable,
  negativeChange,
  weightRemoved,
  disconnected,
  staleData,
}

/// Result status when attempting to start a Recipe Scale session.
enum StartSessionResult {
  started,
  invalidRecipe,
  scaleDisconnected,
  ownedByEspresso,
}

/// Real-time sequential weighing controller for CREMA Recipe Scale Mode.
///
/// Key guarantees:
/// - Reuses the existing [ScaleController] — never opens a second BLE stack.
/// - Enforces exclusive scale session ownership via [ScaleOwnershipCoordinator].
/// - Computes incremental ingredient weights WITHOUT requiring tare between
///   ingredients:
///     `ingredientActual = currentCumulative - previousStepReference`
/// - Performs real-time reliability checks (stability, fluctuation, negative
///   change, unexpected weight removal, disconnection, stale data).
/// - Triggers [VoiceAssistant.announceRecipeAlert] strictly on stable
///   out-of-range readings (never within range / exact / boundary).
/// - Saves immutable [RecipeSession] snapshots decoupled from editable
///   [DrinkRecipe] templates.
class RecipeWeighingController extends ChangeNotifier {
  RecipeWeighingController({
    required this.scale,
    required this.repository,
    required this.ownership,
    this.voice,
    DateTime Function()? clock,
    this.staleThreshold = const Duration(milliseconds: 2500),
    this.stabilityWindow = const Duration(milliseconds: 450),
    this.enableStaleTimer = true,
  }) : _clock = clock ?? DateTime.now {
    _scaleSub = scale.readings.listen(_onReading);
    scale.addListener(_onScaleChanged);
  }

  final ScaleController scale;
  final RecipeRepository repository;
  final ScaleOwnershipCoordinator ownership;
  final VoiceAssistant? voice;
  final DateTime Function() _clock;
  final Duration staleThreshold;
  final Duration stabilityWindow;
  final bool enableStaleTimer;

  static const double stabilityDeltaGrams = 0.15;
  static const double negativeThresholdGrams = -0.2;
  static const double removalDropThresholdGrams = 1.5;

  /// Avoids yelling "below range" while the vessel is still completely empty
  /// at the start of a step before the user starts pouring. Once weight rises
  /// past this threshold and settles below minimum, voice alert fires.
  static const double voiceMinDetectedWeightGrams = 0.2;

  StreamSubscription<ScaleReading>? _scaleSub;
  Timer? _staleTimer;

  RecipeWeighPhase _phase = RecipeWeighPhase.idle;
  DrinkRecipe? _activeRecipe;
  List<RecipeIngredient> _orderedIngredients = const [];
  List<RecipeSessionIngredient?> _recorded = [];
  int _currentIndex = 0;

  DateTime? _sessionStartedAt;
  bool _isDemoSession = false;
  double _initialBaseline = 0.0;
  double _previousReference = 0.0;
  double _currentCumulative = 0.0;
  double _stepPeakWeight = 0.0;
  double _demoSimulatedCumulative = 0.0;

  bool _scaleStableFlag = true;
  bool _isStable = true;
  DateTime? _lastReadingAt;
  final List<({DateTime at, double grams})> _recentSamples = [];
  WeightReliability _reliability = WeightReliability.reliable;

  /// Set when user goes BACK to inspect a completed step and explicitly chooses
  /// to reweigh/revise it. Preserves original weight and increments revision.
  int? _revisingIndex;
  RecipeSessionIngredient? _revisionTarget;
  RecipeSession? _lastCompletedSession;
  bool _disposed = false;

  RecipeWeighPhase get phase => _phase;
  bool get isActive =>
      _phase == RecipeWeighPhase.awaitingTare ||
      _phase == RecipeWeighPhase.weighing ||
      _phase == RecipeWeighPhase.paused;
  bool get isCompleted => _phase == RecipeWeighPhase.completed;
  bool get isPaused => _phase == RecipeWeighPhase.paused;
  bool get isDemoSession => _isDemoSession;
  bool get blockedByOtherMode =>
      !ownership.canAcquire(ScaleOwner.recipeScale);

  DrinkRecipe? get activeRecipe => _activeRecipe;
  List<RecipeIngredient> get ingredients =>
      List.unmodifiable(_orderedIngredients);
  int get currentIndex => _currentIndex;
  int get totalSteps => _orderedIngredients.length;
  int get completedCount =>
      _recorded.where((item) => item != null).length;
  double get overallProgress =>
      totalSteps == 0 ? 0.0 : (completedCount / totalSteps).clamp(0.0, 1.0);

  RecipeIngredient? get currentIngredient {
    if (_orderedIngredients.isEmpty ||
        _currentIndex < 0 ||
        _currentIndex >= _orderedIngredients.length) {
      return null;
    }
    return _orderedIngredients[_currentIndex];
  }

  RecipeSessionIngredient? recordedAt(int index) {
    if (index < 0 || index >= _recorded.length) return null;
    return _recorded[index];
  }

  List<RecipeSessionIngredient?> get recordedSteps =>
      List.unmodifiable(_recorded);

  RecipeSession? get lastCompletedSession => _lastCompletedSession;
  bool get isRevisingPreviousStep => _revisingIndex != null;

  double get initialBaseline => _initialBaseline;
  double get previousReference => _previousReference;
  double get currentCumulativeWeight => _currentCumulative;
  double get demoSimulatedCumulative => _demoSimulatedCumulative;

  /// Incremental weight of the current ingredient step:
  /// `Current Cumulative Weight − Previous Step Reference`.
  double get currentIngredientWeight =>
      _cleanZero(_currentCumulative - _previousReference);

  /// Live tolerance evaluation for the current ingredient (null if inactive).
  ToleranceEvaluation? get currentEvaluation {
    final ingredient = currentIngredient;
    if (ingredient == null || !ingredient.isValid) return null;
    return ToleranceEngine.evaluateIngredient(
      ingredient,
      currentIngredientWeight,
    );
  }

  WeightReliability get reliability => _reliability;
  bool get isStable => _isStable;
  bool get isDisconnected => _reliability == WeightReliability.disconnected;
  bool get isStale => _reliability == WeightReliability.staleData;
  DateTime? get lastReadingAt => _lastReadingAt;

  /// True when the user is allowed to press NEXT to confirm the current step.
  bool get canConfirmNext {
    if (_phase != RecipeWeighPhase.weighing) return false;
    final ingredient = currentIngredient;
    if (ingredient == null || !ingredient.isValid) return false;
    return _reliability == WeightReliability.reliable;
  }

  /// True when there is a previous step the user can inspect via BACK.
  bool get canGoBack =>
      (_phase == RecipeWeighPhase.weighing ||
          _phase == RecipeWeighPhase.paused) &&
      _currentIndex > 0;

  /// True when there is at least one confirmed step that can be undone.
  bool get canUndo =>
      (_phase == RecipeWeighPhase.weighing ||
          _phase == RecipeWeighPhase.paused) &&
      _revisingIndex == null &&
      _recorded.any((item) => item != null);

  /// Starts a new Recipe Scale Mode weighing session for [recipe].
  StartSessionResult startSession(DrinkRecipe recipe) {
    if (!recipe.isReadyToWeigh) {
      return StartSessionResult.invalidRecipe;
    }
    if (!scale.isConnected && !scale.isDemo) {
      return StartSessionResult.scaleDisconnected;
    }
    if (!ownership.tryAcquire(ScaleOwner.recipeScale)) {
      return StartSessionResult.ownedByEspresso;
    }

    _activeRecipe = recipe;
    _orderedIngredients = recipe.orderedIngredients;
    _recorded = List<RecipeSessionIngredient?>.filled(
      _orderedIngredients.length,
      null,
    );
    _currentIndex = 0;
    _sessionStartedAt = _clock();
    _isDemoSession = scale.isDemo;
    _initialBaseline = 0.0;
    _previousReference = 0.0;
    _currentCumulative = scale.isDemo ? 0.0 : scale.grams;
    _demoSimulatedCumulative = 0.0;
    _stepPeakWeight = 0.0;
    _revisingIndex = null;
    _revisionTarget = null;
    _lastCompletedSession = null;
    _recentSamples.clear();
    _scaleStableFlag = scale.stable;
    _isStable = scale.stable;
    _lastReadingAt = scale.isDemo ? _clock() : scale.lastReadingAt;
    _reliability = WeightReliability.reliable;
    _phase = RecipeWeighPhase.awaitingTare;
    voice?.resetRecipeStep();
    _startStaleMonitor();
    notifyListeners();
    return StartSessionResult.started;
  }

  /// Tares the scale after placing the container and begins weighing step 1.
  void tareAndStart() {
    if (_phase != RecipeWeighPhase.awaitingTare) return;
    if (!scale.isConnected && !scale.isDemo) {
      _reliability = WeightReliability.disconnected;
      notifyListeners();
      return;
    }
    scale.tare();
    _initialBaseline = scale.isDemo ? 0.0 : scale.grams;
    _previousReference = _initialBaseline;
    _currentCumulative = _initialBaseline;
    _demoSimulatedCumulative = 0.0;
    _stepPeakWeight = 0.0;
    _recentSamples.clear();
    final now = _clock();
    _lastReadingAt = now;
    _scaleStableFlag = true;
    _isStable = true;
    _reliability = WeightReliability.reliable;
    _phase = RecipeWeighPhase.weighing;
    voice?.resetRecipeStep();
    HapticFeedback.selectionClick();
    notifyListeners();
  }

  /// Confirms the current ingredient and moves to the next step (or saves the
  /// completed [RecipeSession] snapshot on the final step).
  Future<RecipeSession?> confirmNext() async {
    if (!canConfirmNext) return null;
    final ingredient = currentIngredient!;
    final eval = ToleranceEngine.evaluateIngredient(
      ingredient,
      currentIngredientWeight,
    );
    final now = _clock();

    final targetIndex = _revisingIndex ?? _currentIndex;
    final priorRevision = _revisionTarget;
    final recordedEntry = RecipeSessionIngredient(
      id: priorRevision?.id ?? generateRecipeId('step'),
      templateIngredientId: ingredient.id,
      name: ingredient.name,
      order: ingredient.order,
      targetWeight: eval.targetWeight,
      allowedBelow: eval.allowedBelow,
      allowedAbove: eval.allowedAbove,
      minimumAllowed: eval.minimumAllowed,
      maximumAllowed: eval.maximumAllowed,
      actualWeight: eval.actualWeight,
      cumulativeWeight: _cleanZero(_currentCumulative),
      previousReferenceWeight: _cleanZero(_previousReference),
      difference: eval.difference,
      status: eval.status,
      recordedAt: priorRevision?.recordedAt ?? now,
      wasEdited: priorRevision != null,
      revisionCount: priorRevision == null ? 0 : priorRevision.revisionCount + 1,
      originalActualWeight: priorRevision == null
          ? null
          : (priorRevision.originalActualWeight ?? priorRevision.actualWeight),
      editedAt: priorRevision == null ? null : now,
    );

    _recorded[targetIndex] = recordedEntry;
    final wasRevising = _revisingIndex != null;
    _revisingIndex = null;
    _revisionTarget = null;

    // Advance reference WITHOUT taring between ingredients!
    _previousReference = _cleanZero(_currentCumulative);
    _stepPeakWeight = 0.0;
    _recentSamples.clear();
    voice?.resetRecipeStep();
    HapticFeedback.mediumImpact();

    if (wasRevising) {
      // Find the first unrecorded step after revision, or return to the end.
      final nextUnrecorded = _recorded.indexWhere((e) => e == null);
      if (nextUnrecorded != -1) {
        _currentIndex = nextUnrecorded;
        // Reference must match the cumulative weight of the last completed step
        // before nextUnrecorded.
        _previousReference = nextUnrecorded == 0
            ? _initialBaseline
            : (_recorded[nextUnrecorded - 1]?.cumulativeWeight ??
                _initialBaseline);
        notifyListeners();
        return null;
      }
      return _finalizeSession(now);
    }

    if (_currentIndex + 1 < _orderedIngredients.length) {
      _currentIndex++;
      notifyListeners();
      return null;
    }

    return _finalizeSession(now);
  }

  Future<RecipeSession> _finalizeSession(DateTime completedAt) async {
    final recipe = _activeRecipe!;
    final finalIngredients = <RecipeSessionIngredient>[];
    for (final entry in _recorded) {
      if (entry != null) finalIngredients.add(entry);
    }
    final total = finalIngredients.fold<double>(
      0.0,
      (sum, item) => sum + item.actualWeight,
    );

    final session = RecipeSession(
      id: generateRecipeId('rsess'),
      recipeId: recipe.id,
      recipeName: recipe.name,
      startedAt: _sessionStartedAt ?? completedAt,
      completedAt: completedAt,
      initialBaselineWeight: _cleanZero(_initialBaseline),
      totalWeight: _cleanZero(total),
      status: finalIngredients.length == _orderedIngredients.length
          ? RecipeSessionStatus.completed
          : RecipeSessionStatus.partial,
      ingredients: finalIngredients,
      demo: _isDemoSession,
      scaleName: _isDemoSession ? 'Demo scale' : scale.deviceName,
      scaleId: _isDemoSession ? null : scale.boundDeviceId,
      coffeeDoseGrams: recipe.coffeeDoseGrams,
      espressoYieldGrams: recipe.espressoYieldGrams,
    );

    _lastCompletedSession = session;
    _phase = RecipeWeighPhase.completed;
    _stopStaleMonitor();
    voice?.resetRecipeStep();
    ownership.release(ScaleOwner.recipeScale);
    notifyListeners();

    await repository.saveSession(session);
    return session;
  }

  /// Moves back one step for inspection. If that step was already confirmed,
  /// the UI should show it as recorded and ask for explicit confirmation before
  /// calling [beginReviseStep].
  void goBackToInspect() {
    if (!canGoBack) return;
    _currentIndex--;
    _revisingIndex = null;
    _revisionTarget = null;
    voice?.resetRecipeStep();
    notifyListeners();
  }

  /// Explicitly enters revision mode for a confirmed step after user consent.
  void beginReviseStep(int index) {
    if (index < 0 || index >= _recorded.length) return;
    final existing = _recorded[index];
    if (existing == null) return;
    _currentIndex = index;
    _revisingIndex = index;
    _revisionTarget = existing;
    _previousReference = existing.previousReferenceWeight;
    _stepPeakWeight = math.max(0.0, currentIngredientWeight);
    _recentSamples.clear();
    _phase = RecipeWeighPhase.weighing;
    voice?.resetRecipeStep();
    HapticFeedback.selectionClick();
    notifyListeners();
  }

  /// Cancels inspecting/revising and jumps forward to the active unrecorded step.
  void returnToCurrentStep() {
    final nextUnrecorded = _recorded.indexWhere((e) => e == null);
    if (nextUnrecorded == -1) return;
    _currentIndex = nextUnrecorded;
    _revisingIndex = null;
    _revisionTarget = null;
    _previousReference = nextUnrecorded == 0
        ? _initialBaseline
        : (_recorded[nextUnrecorded - 1]?.cumulativeWeight ?? _initialBaseline);
    voice?.resetRecipeStep();
    notifyListeners();
  }

  /// Undoes the most recently confirmed ingredient and restores its reference.
  void undoLastStep() {
    if (!canUndo) return;
    final lastIndex = _recorded.lastIndexWhere((e) => e != null);
    if (lastIndex == -1) return;
    final removed = _recorded[lastIndex]!;
    _recorded[lastIndex] = null;
    _currentIndex = lastIndex;
    _previousReference = removed.previousReferenceWeight;
    _stepPeakWeight = math.max(0.0, currentIngredientWeight);
    _recentSamples.clear();
    voice?.resetRecipeStep();
    HapticFeedback.selectionClick();
    notifyListeners();
  }

  /// Restarts weighing for the current ingredient using the current live weight
  /// as the new step reference (or keeping previous reference if requested).
  void reweighCurrent({bool resetReferenceToCurrent = false}) {
    if (_phase != RecipeWeighPhase.weighing &&
        _phase != RecipeWeighPhase.paused) {
      return;
    }
    if (resetReferenceToCurrent) {
      _previousReference = _cleanZero(_currentCumulative);
    }
    _stepPeakWeight = 0.0;
    _recentSamples.clear();
    _reliability = (scale.isConnected || scale.isDemo)
        ? WeightReliability.reliable
        : WeightReliability.disconnected;
    _phase = RecipeWeighPhase.weighing;
    voice?.resetRecipeStep();
    HapticFeedback.selectionClick();
    notifyListeners();
  }

  void togglePause() {
    if (_phase == RecipeWeighPhase.weighing) {
      _phase = RecipeWeighPhase.paused;
      voice?.resetRecipeStep();
      HapticFeedback.selectionClick();
      notifyListeners();
    } else if (_phase == RecipeWeighPhase.paused) {
      if (!scale.isConnected && !scale.isDemo) {
        _reliability = WeightReliability.disconnected;
        notifyListeners();
        return;
      }
      _phase = RecipeWeighPhase.weighing;
      if (_isDemoSession || _lastReadingAt == null) {
        _lastReadingAt = _clock();
      }
      _evaluateReliability();
      HapticFeedback.lightImpact();
      notifyListeners();
    }
  }

  /// Ends the active session without saving a completed record and releases
  /// exclusive Bluetooth scale ownership.
  void cancelSession() {
    _stopStaleMonitor();
    _phase = RecipeWeighPhase.idle;
    _activeRecipe = null;
    _orderedIngredients = const [];
    _recorded = [];
    _currentIndex = 0;
    _revisingIndex = null;
    _revisionTarget = null;
    _recentSamples.clear();
    _reliability = WeightReliability.reliable;
    voice?.resetRecipeStep();
    ownership.release(ScaleOwner.recipeScale);
    notifyListeners();
  }

  /// Clears completion state after navigating away from the summary screen.
  void clearCompleted() {
    if (_phase != RecipeWeighPhase.completed) return;
    _phase = RecipeWeighPhase.idle;
    _activeRecipe = null;
    _orderedIngredients = const [];
    _recorded = [];
    _currentIndex = 0;
    _lastCompletedSession = null;
    notifyListeners();
  }

  /// Demo-only helper so Recipe Scale Mode can be exercised end-to-end without
  /// a physical BLE scale. Never runs when connected to a real scale.
  void setDemoWeight(double cumulativeGrams, {bool stable = true}) {
    if (!_isDemoSession || !scale.isDemo) return;
    _demoSimulatedCumulative = math.max(0.0, cumulativeGrams);
    _ingestReading(
      ScaleReading(
        grams: _demoSimulatedCumulative,
        stable: stable,
        timestamp: _clock(),
        frame: 'demo',
      ),
    );
  }

  /// Demo-only helper to add a delta to the simulated cumulative weight.
  void addDemoWeight(double deltaGrams, {bool stable = true}) {
    setDemoWeight(_demoSimulatedCumulative + deltaGrams, stable: stable);
  }

  void _onScaleChanged() {
    if (_disposed) return;
    if (!isActive) return;
    final available = scale.isConnected || scale.isDemo;
    if (!available) {
      if (_phase == RecipeWeighPhase.weighing) {
        _phase = RecipeWeighPhase.paused;
      }
      _reliability = WeightReliability.disconnected;
      _isStable = false;
      voice?.resetRecipeStep();
      notifyListeners();
      return;
    }
    if (_reliability == WeightReliability.disconnected) {
      _reliability = WeightReliability.staleData;
      notifyListeners();
    }
  }

  void _onReading(ScaleReading reading) {
    if (_disposed || !isActive) return;
    if (reading.unitChanged) return;
    if (!scale.isConnected && !scale.isDemo) return;
    // Ignore unrelated demo readings while user controls manual demo pours.
    if (_isDemoSession && reading.frame == 'demo' && reading.grams == 0) {
      if (_phase == RecipeWeighPhase.awaitingTare) {
        _currentCumulative = 0;
        _lastReadingAt = reading.timestamp;
        notifyListeners();
      }
      return;
    }
    _ingestReading(reading);
  }

  void _ingestReading(ScaleReading reading) {
    final now = reading.timestamp;
    _lastReadingAt = now;
    _scaleStableFlag = reading.stable;
    _currentCumulative = reading.grams;

    if (_phase == RecipeWeighPhase.awaitingTare) {
      notifyListeners();
      return;
    }
    if (_phase != RecipeWeighPhase.weighing) {
      return;
    }

    _recentSamples.add((at: now, grams: reading.grams));
    final cutoff = now.subtract(stabilityWindow);
    _recentSamples.removeWhere((s) => s.at.isBefore(cutoff));
    if (_recentSamples.length > 40) {
      _recentSamples.removeRange(0, _recentSamples.length - 40);
    }

    final stepWeight = currentIngredientWeight;
    if (stepWeight > _stepPeakWeight) {
      _stepPeakWeight = stepWeight;
    }

    _evaluateReliability(now: now);
    _maybeAnnounceVoiceAlert();
    notifyListeners();
  }

  void _evaluateReliability({DateTime? now}) {
    if (!scale.isConnected && !scale.isDemo) {
      _reliability = WeightReliability.disconnected;
      _isStable = false;
      return;
    }

    final referenceNow = now ?? _clock();
    if (!_isDemoSession && _lastReadingAt != null) {
      if (referenceNow.difference(_lastReadingAt!) > staleThreshold) {
        _reliability = WeightReliability.staleData;
        _isStable = false;
        return;
      }
    }

    // Check rolling stability window plus the scale's own stability flag.
    var windowStable = true;
    if (_recentSamples.length >= 2) {
      var minW = _recentSamples.first.grams;
      var maxW = _recentSamples.first.grams;
      for (final sample in _recentSamples) {
        if (sample.grams < minW) minW = sample.grams;
        if (sample.grams > maxW) maxW = sample.grams;
      }
      windowStable = (maxW - minW) <= stabilityDeltaGrams;
    }
    _isStable = _scaleStableFlag && windowStable;

    final stepWeight = currentIngredientWeight;
    if (stepWeight < negativeThresholdGrams) {
      _reliability = WeightReliability.negativeChange;
      return;
    }

    if (_stepPeakWeight >= removalDropThresholdGrams &&
        (_stepPeakWeight - stepWeight) > removalDropThresholdGrams) {
      _reliability = WeightReliability.weightRemoved;
      return;
    }

    if (!_isStable) {
      _reliability = WeightReliability.unstable;
      return;
    }

    _reliability = WeightReliability.reliable;
  }

  void _maybeAnnounceVoiceAlert() {
    if (_phase != RecipeWeighPhase.weighing) return;
    if (_reliability != WeightReliability.reliable) return;
    if (!_isStable) return;
    final eval = currentEvaluation;
    if (eval == null) return;
    if (eval.actualWeight < voiceMinDetectedWeightGrams) {
      // Vessel is still empty at the start of this step; don't announce yet.
      return;
    }
    voice?.announceRecipeAlert(eval.status);
  }

  void _startStaleMonitor() {
    _stopStaleMonitor();
    if (!enableStaleTimer) return;
    _staleTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_disposed || _phase != RecipeWeighPhase.weighing) return;
      if (_isDemoSession) return;
      final before = _reliability;
      _evaluateReliability();
      if (_reliability != before) {
        notifyListeners();
      }
    });
  }

  void _stopStaleMonitor() {
    _staleTimer?.cancel();
    _staleTimer = null;
  }

  static double _cleanZero(double value) =>
      value.abs() < 1e-6 ? 0.0 : value;

  @override
  void dispose() {
    _disposed = true;
    _stopStaleMonitor();
    ownership.release(ScaleOwner.recipeScale);
    _scaleSub?.cancel();
    scale.removeListener(_onScaleChanged);
    super.dispose();
  }
}
