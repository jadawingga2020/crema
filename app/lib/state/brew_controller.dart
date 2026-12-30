import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analysis/extraction_analyzer.dart';
import '../analysis/flow_rate_calculator.dart';
import '../models/extraction_profile.dart';
import '../models/scale_reading.dart';
import '../models/shot.dart';
import '../models/time_series.dart';
import '../services/ble/scale_controller.dart';
import '../services/ble/scale_ownership.dart';
import '../services/pressure/pressure_data_source.dart';
import '../services/shot_repository.dart';
import '../services/voice_assistant.dart';
import 'auto_shot_detector.dart';

/// Shot workflow states:
///
/// IDLE -> ARMED -> COUNTDOWN -> PRE_INFUSION -> EXTRACTION -> COMPLETED.
///
/// A paused extraction keeps [BrewPhase.extraction] with [BrewController.isPaused]
/// set, so the workflow states stay explicit while pause/resume remains a
/// reversible runtime flag.
enum BrewPhase { idle, armed, countdown, preInfusion, extraction, completed }

class BrewController extends ChangeNotifier {
  BrewController({
    required this.scale,
    required this.repository,
    required this.prefs,
    Stopwatch? watch,
    Stopwatch? phaseWatch,
    PressureDataSource? pressureSource,
    this.voice,
    this.ownership,
  }) : _watch = watch ?? Stopwatch(),
       _phaseWatch = phaseWatch ?? Stopwatch(),
       _pressureSource = pressureSource {
    _loadPrefs();
    _detector = AutoShotDetector(minWeightDelta: _firstDripThreshold);
    _recomputeAnalysis();
    _scaleSub = scale.readings.listen(_onReading);
    _pressureSub = pressureSource?.readings.listen(_onPressure);
    scale.addListener(_onScaleChanged);
  }

  final ScaleController scale;
  final ShotRepository repository;
  final SharedPreferences prefs;
  final PressureDataSource? _pressureSource;
  final VoiceAssistant? voice;
  final ScaleOwnershipCoordinator? ownership;

  static const _kDose = 'crema.dose';
  static const _kRatio = 'crema.ratio';
  static const _kAutoStop = 'crema.autoStop';

  /// Kept under the old storage key so saved preferences survive the upgrade
  /// from the auto-start builds.
  static const _kAutoFinish = 'crema.autoDetect';
  static const _kHaptics = 'crema.haptics';
  static const _kProfile = 'crema.extractionProfile';
  static const _kFlowWindow = 'crema.flowWindow';
  static const _kCountdown = 'crema.countdownSeconds';
  static const _kFirstDripThreshold = 'crema.firstDripThreshold';

  /// Default countdown before pre-infusion timing starts, in seconds.
  static const int defaultCountdownSeconds = 3;

  /// Supported countdown durations (seconds).
  static const List<int> countdownChoices = [2, 3, 5];

  /// Preset first-drip weight thresholds (grams) offered in Settings.
  static const List<double> firstDripChoices = [0.3, 0.5, 0.8];

  /// Short arming moment that shows "Preparing your shot..." before the
  /// configurable countdown begins. Not part of the shot timer.
  static const double armPrepSeconds = 0.7;

  static const int _maxLiveSamples = 1800; // 3 min @ 10 Hz ring cap
  static const int _stillTicksStop = 30; // 3 s of no coffee flow (100 ms ticks)
  static const double _stillGainGrams = 0.2;
  static const double _minSavedYieldGrams = 1.0;
  static const double _minSavedExtractionSeconds = 3.0;

  double _dose = 18.0;
  double _ratio = 2.0;
  bool _autoStop = true;
  bool _autoFinish = true;
  bool _haptics = true;
  ExtractionProfile _profile = ExtractionProfile.defaults;
  double _flowWindow = FlowRateCalculator.defaultWindowSeconds;
  int _countdownSeconds = defaultCountdownSeconds;
  double _firstDripThreshold = AutoShotDetector.defaultMinWeightDelta;

  double _autoStopRefWeight = 0;
  int _autoStillTicks = 0;
  double _autoLastGainTotal = 0;
  double? _autoEndTotal;

  BrewPhase _phase = BrewPhase.idle;
  bool _paused = false;
  bool _scaleLost = false;

  late AutoShotDetector _detector;
  final Stopwatch _watch;
  final Stopwatch _phaseWatch;
  Timer? _ticker;
  StreamSubscription<ScaleReading>? _scaleSub;
  StreamSubscription<PressureReading>? _pressureSub;
  final StreamController<Shot> _finishedController =
      StreamController<Shot>.broadcast();

  final List<FlowSample> _curve = [];
  final List<TimeSeriesSample> _series = [];
  final List<({double at, double bar})> _pressureReadings = [];
  DateTime? _startedAtWall; // A: pre-infusion start
  DateTime? _firstDripAtWall; // B: first drip confirmed
  DateTime? _completedAtWall; // C: shot end
  late ExtractionAnalysis _analysis;
  List<TimeSeriesSample> _labeledSeries = const [];
  double _baseline = 0;
  double _yield = 0;
  double _peakFlow = 0;
  double _smoothedFlow = 0;
  double _firstDrop = 0;
  double? _firstDripWeight;
  double _preInfusionSeconds = 0;
  double? _lastWeight;
  DateTime? _lastAt;
  DateTime? _lastSampleAt;
  bool _targetReached = false;
  bool _isDemoShot = false;
  Shot? _lastShot;
  bool _disposed = false;

  double get dose => _dose;
  double get ratio => _ratio;
  double get target => _dose * _ratio;
  double get yieldGrams => _yield;
  double get progress => target <= 0 ? 0 : (_yield / target).clamp(0.0, 1.0);
  double get remaining => math.max(0, target - _yield);
  int get countdownSeconds => _countdownSeconds;
  int get countdownChoice => _countdownSeconds;
  double get firstDripThreshold => _firstDripThreshold;
  static List<int> get supportedCountdowns => countdownChoices;

  /// TOTAL TIME (`T2 - T1`): strictly starts at `00:00.0` ONLY when First Drip
  /// is confirmed by the scale. Remains `00:00.0` during IDLE, ARMED,
  /// COUNTDOWN, and PRE_INFUSION.
  double get totalElapsed {
    if (_phase == BrewPhase.completed) return _lastShot?.totalDuration ?? 0;
    if (_phase == BrewPhase.extraction) {
      return extractionElapsed;
    }
    return 0;
  }

  /// Seconds counted from T0 (countdown completed) while waiting for the first
  /// drip; frozen at `T1 - T0` once first drip is confirmed and kept fixed
  /// throughout extraction and completion.
  double get preInfusionElapsed {
    if (_phase == BrewPhase.completed) {
      return _lastShot?.preInfusionSeconds ?? 0;
    }
    if (_phase == BrewPhase.preInfusion) return _totalNow();
    if (_phase == BrewPhase.extraction) return _preInfusionSeconds;
    return 0;
  }

  /// Legacy name for the pre-infusion duration shown by older UI/tests.
  double get preInfusionWait => preInfusionElapsed;

  /// Extraction clock (`T2 - T1`). Starts simultaneously with [totalElapsed]
  /// when First Drip is confirmed.
  double get extractionElapsed {
    if (_phase == BrewPhase.completed) return _lastShot?.duration ?? 0;
    if (_phase == BrewPhase.extraction) {
      return math.max(0.0, _totalNow() - _preInfusionSeconds);
    }
    return 0;
  }

  /// Extraction clock (C-B live). Pre-infusion time is exposed separately so
  /// the two phases never get mixed.
  double get elapsed => extractionElapsed;

  double get averageFlow {
    final seconds = extractionElapsed;
    if (seconds < 0.25) return 0;
    return (_yield / seconds).clamp(0.0, 12.0);
  }

  /// Live first-drip timestamp on the shot timeline (`T1 - T0`), or null
  /// before the first drip is confirmed by the scale.
  double? get firstDripTime {
    if (_phase == BrewPhase.completed) {
      final shot = _lastShot;
      if (shot == null || shot.firstDrop <= 0) return null;
      return shot.firstDrop;
    }
    if (_phase == BrewPhase.extraction && _firstDrop > 0) return _firstDrop;
    return null;
  }

  double get currentFlow =>
      _phase == BrewPhase.extraction && !_paused ? _smoothedFlow : 0;
  double get peakFlow => _peakFlow;
  double get firstDrop => _firstDrop;

  /// Coffee weight above baseline (grams) when the first drip was confirmed,
  /// or null before first drip.
  double? get firstDripWeight => _firstDripWeight;
  bool get targetReached => _targetReached;
  bool get autoStop => _autoStop;
  bool get autoFinish => _autoFinish;
  bool get haptics => _haptics;
  BrewPhase get phase => _phase;
  bool get isPaused => _paused;

  /// Remaining countdown seconds while in [BrewPhase.countdown], else 0.
  double get countdownRemaining {
    if (_phase != BrewPhase.countdown) return 0;
    final t = _phaseWatch.elapsedMicroseconds / 1000000.0;
    return (armPrepSeconds + _countdownSeconds - t)
        .clamp(0.0, _countdownSeconds.toDouble());
  }

  /// 0..1 countdown progress for subtle UI indicators only.
  double get countdownProgress {
    if (_phase != BrewPhase.countdown || _countdownSeconds <= 0) return 0;
    return 1 - (countdownRemaining / _countdownSeconds);
  }

  bool get isArmed => _phase == BrewPhase.armed;
  bool get isCountingDown => _phase == BrewPhase.countdown;
  bool get isPreInfusing => _phase == BrewPhase.preInfusion;
  bool get isExtracting => _phase == BrewPhase.extraction;
  bool get isCompleted => _phase == BrewPhase.completed;

  /// True while coffee is actively flowing during extraction (not paused).
  bool get isBrewing =>
      _phase == BrewPhase.extraction && !_paused;

  /// Any shot phase where the user can still cancel or stop the run.
  bool get isRunning =>
      _phase == BrewPhase.armed ||
      _phase == BrewPhase.countdown ||
      _phase == BrewPhase.preInfusion ||
      _phase == BrewPhase.extraction;

  /// True after pre-infusion timing has started (pre-infusion or extraction),
  /// including a paused extraction.
  bool get isActive =>
      _phase == BrewPhase.preInfusion || _phase == BrewPhase.extraction;

  /// True when the scale dropped out during a running shot.
  bool get scaleLost => _scaleLost;

  List<FlowSample> get curve => List.unmodifiable(_curve);
  ExtractionProfile get profile => _profile;
  double get flowWindowSeconds => _flowWindow;

  /// Live analysis of the current run (derived flow, confirmed phases,
  /// markers and metrics). Recomputes whenever samples, profile or window
  /// change; empty before a shot starts.
  ExtractionAnalysis get liveAnalysis => _analysis;

  /// Phase-labeled timestamped samples for the current run.
  List<TimeSeriesSample> get timeSeries => _labeledSeries;

  /// Optional real pressure sensor. Null in the shipped app until a real
  /// source is connected, so pressure stays unmeasured (never simulated).
  PressureDataSource? get pressureSource => _pressureSource;
  bool get hasPressureSource => _pressureSource?.isConnected ?? false;
  Shot? get lastShot => _lastShot;
  Stream<Shot> get finishedShots => _finishedController.stream;

  bool get _scaleAvailable => scale.isConnected || scale.isDemo;

  double _totalNow() {
    final seconds = _watch.elapsedMicroseconds / 1000000.0;
    return seconds.isFinite && seconds > 0 ? seconds : 0.0;
  }

  void _loadPrefs() {
    final storedDose = prefs.getDouble(_kDose);
    _dose = (storedDose != null && storedDose.isFinite)
        ? storedDose.clamp(8.0, 40.0).toDouble()
        : 18.0;
    final storedRatio = prefs.getDouble(_kRatio);
    _ratio = (storedRatio != null && storedRatio.isFinite)
        ? storedRatio.clamp(1.0, 4.0).toDouble()
        : 2.0;
    _autoStop = prefs.getBool(_kAutoStop) ?? true;
    _autoFinish = prefs.getBool(_kAutoFinish) ?? true;
    _haptics = prefs.getBool(_kHaptics) ?? true;
    _profile = ExtractionProfile.fromJsonString(prefs.getString(_kProfile));
    _flowWindow = FlowRateCalculator.normalizeWindow(
      prefs.getDouble(_kFlowWindow) ?? FlowRateCalculator.defaultWindowSeconds,
    );
    final storedCountdown = prefs.getInt(_kCountdown);
    _countdownSeconds = countdownChoices.contains(storedCountdown)
        ? storedCountdown!
        : defaultCountdownSeconds;
    final storedThreshold = prefs.getDouble(_kFirstDripThreshold);
    _firstDripThreshold = (storedThreshold != null && storedThreshold.isFinite
            ? storedThreshold
            : AutoShotDetector.defaultMinWeightDelta)
        .clamp(0.2, 2.0)
        .toDouble();
  }

  void setDose(double value) {
    if (!value.isFinite) return;
    _dose = value.clamp(8.0, 40.0).toDouble();
    prefs.setDouble(_kDose, _dose);
    notifyListeners();
  }

  void setRatio(double value) {
    if (!value.isFinite) return;
    _ratio = value.clamp(1.0, 4.0).toDouble();
    prefs.setDouble(_kRatio, _ratio);
    notifyListeners();
  }

  void setAutoStop(bool value) {
    _autoStop = value;
    prefs.setBool(_kAutoStop, value);
    notifyListeners();
  }

  void setAutoFinish(bool value) {
    if (_autoFinish == value) return;
    _autoFinish = value;
    prefs.setBool(_kAutoFinish, value);
    notifyListeners();
  }

  void setHaptics(bool value) {
    _haptics = value;
    prefs.setBool(_kHaptics, value);
    notifyListeners();
  }

  /// Sets the start countdown duration. Only 2, 3 or 5 seconds are accepted;
  /// anything else falls back to the default 3 seconds.
  void setCountdownSeconds(int seconds) {
    final next = countdownChoices.contains(seconds)
        ? seconds
        : defaultCountdownSeconds;
    if (next == _countdownSeconds) return;
    _countdownSeconds = next;
    prefs.setInt(_kCountdown, next);
    notifyListeners();
  }

  /// Configures the minimum first-drip weight delta (grams). The value is
  /// clamped to 0.2..2.0 g and reused for the next detection.
  void setFirstDripThreshold(double grams) {
    if (!grams.isFinite) return;
    final next = grams.clamp(0.2, 2.0).toDouble();
    if ((next - _firstDripThreshold).abs() < 1e-9) return;
    _firstDripThreshold = next;
    prefs.setDouble(_kFirstDripThreshold, next);
    final oldBaseline = _detector.baseline;
    _detector = AutoShotDetector(minWeightDelta: next);
    if (oldBaseline != null) _detector.setBaseline(oldBaseline);
    notifyListeners();
  }

  /// Saves a user-edited extraction profile. Values are sanitized so phase
  /// windows stay ordered and the decline threshold stays below build-up flow.
  void setProfile(ExtractionProfile value) {
    final next = value.sanitized();
    _profile = next;
    prefs.setString(_kProfile, next.toJsonString());
    _recomputeAnalysis();
    notifyListeners();
  }

  void resetProfile() => setProfile(ExtractionProfile.defaults);

  /// Sets the trailing window (seconds) used to derive flow from weight.
  /// Persisted so live graphs and saved-shot replay use the same smoothing.
  void setFlowWindow(double seconds) {
    final next = FlowRateCalculator.normalizeWindow(seconds);
    if ((next - _flowWindow).abs() < 0.001) return;
    _flowWindow = next;
    prefs.setDouble(_kFlowWindow, next);
    _recomputeAnalysis();
    notifyListeners();
  }

  DataSource get _source =>
      scale.isDemo ? DataSource.demoScale : DataSource.bleScale;

  double? _pressureNear(double at) {
    if (_pressureReadings.isEmpty) return null;
    double? best;
    var bestDelta = double.infinity;
    for (final reading in _pressureReadings) {
      final delta = (reading.at - at).abs();
      if (delta < bestDelta) {
        bestDelta = delta;
        best = reading.bar;
      }
    }
    return bestDelta <= 0.75 ? best : null;
  }

  void _onPressure(PressureReading reading) {
    if (_phase != BrewPhase.extraction || _paused || !reading.bar.isFinite) {
      return;
    }
    _pressureReadings.add((at: _totalNow(), bar: reading.bar));
    if (_pressureReadings.length > 180) {
      _pressureReadings.removeRange(0, _pressureReadings.length - 180);
    }
  }

  void _appendSeriesSample(TimeSeriesSample sample) {
    _series.add(sample);
    if (_series.length > _maxLiveSamples) {
      // Keep the anchor at index 0 and drop oldest even-indexed interior
      // samples so memory stays bounded on very long shots without losing the
      // start of the timeline.
      _series.removeAt(1);
    }
  }

  void _recomputeAnalysis() {
    _analysis = ExtractionAnalyzer.analyze(
      series: List.unmodifiable(_series),
      profile: _profile,
      flowWindowSeconds: _flowWindow,
      finished: _phase == BrewPhase.completed,
    );
    _labeledSeries = _analysis.labeledSeries();
  }

  /// True when Recipe Scale Mode currently owns the shared Bluetooth scale.
  bool get blockedByOtherMode =>
      ownership != null && !ownership!.canAcquire(ScaleOwner.espressoShot);

  /// Starts the smart shot workflow: ARMED ("Preparing your shot...") then the
  /// configured COUNTDOWN. Repeated taps while a shot already runs are ignored.
  void arm() {
    if (_phase != BrewPhase.idle && _phase != BrewPhase.completed) return;
    if (!_scaleAvailable) return;
    if (ownership != null && !ownership!.tryAcquire(ScaleOwner.espressoShot)) {
      return;
    }
    _ticker?.cancel();
    _ticker = null;
    _watch
      ..stop()
      ..reset();
    _phaseWatch
      ..stop()
      ..reset();
    _clearRun();
    _phase = BrewPhase.armed;
    _paused = false;
    _scaleLost = false;
    _isDemoShot = scale.isDemo;
    _lastShot = null;
    final now = DateTime.now();
    _startedAtWall = null;
    _firstDripAtWall = null;
    _completedAtWall = null;
    _detector.reset();
    _detector.update(scale.grams, at: now, stable: scale.stable);
    _baseline = scale.grams;
    _phaseWatch.start();
    voice?.resetShot();
    voice?.onShotEvent(VoiceEvent.start);
    if (_haptics) HapticFeedback.selectionClick();
    _startPhaseTicker();
    notifyListeners();
  }

  /// Legacy name kept for callers; cancels any armed/countdown/pre-infusion
  /// run or discards an extraction without saving a shot.
  void cancelArm() => cancel();

  /// Cancels the current run without ever saving a completed shot. Works in
  /// ARMED, COUNTDOWN, PRE_INFUSION (and discards an in-progress extraction).
  void cancel() {
    if (_phase == BrewPhase.idle || _phase == BrewPhase.completed) return;
    _ticker?.cancel();
    _ticker = null;
    _phaseWatch
      ..stop()
      ..reset();
    _watch
      ..stop()
      ..reset();
    // Move to idle before stopping the demo generator so its final emitted
    // reading cannot start or extend a run.
    _phase = BrewPhase.idle;
    _paused = false;
    _scaleLost = false;
    if (scale.isDemo) scale.stopDemoShot();
    ownership?.release(ScaleOwner.espressoShot);
    voice?.resetShot();
    _clearRun();
    _recomputeAnalysis();
    if (_haptics) HapticFeedback.selectionClick();
    notifyListeners();
  }

  /// Direct extraction start used by deterministic profiling tests and legacy
  /// fixtures. The user-facing Start button always goes through [arm], which
  /// includes ARMED, COUNTDOWN and PRE_INFUSION before extraction.
  Future<void> start({double? baseline}) async {
    if (_phase == BrewPhase.preInfusion ||
        _phase == BrewPhase.extraction ||
        _phase == BrewPhase.armed ||
        _phase == BrewPhase.countdown) {
      return;
    }
    if (ownership != null && !ownership!.tryAcquire(ScaleOwner.espressoShot)) {
      return;
    }
    _ticker?.cancel();
    _ticker = null;
    _phaseWatch
      ..stop()
      ..reset();
    _clearRun();
    _paused = false;
    _scaleLost = false;
    _isDemoShot = scale.isDemo;
    // Demo scale emits a zero reading when started; do this before entering
    // extraction so that synthetic zero isn't ingested as shot data.
    if (scale.isDemo) scale.startDemoShot(target);
    _baseline = baseline ?? scale.grams;
    _phase = BrewPhase.extraction;
    _preInfusionSeconds = 0;
    _firstDrop = 0;
    _autoStillTicks = 0;
    _autoStopRefWeight = 0;
    _autoLastGainTotal = 0;
    _autoEndTotal = null;
    final started = DateTime.now();
    _startedAtWall = started;
    _firstDripAtWall = started;
    _completedAtWall = null;
    _watch
      ..reset()
      ..start();
    _curve.add(const FlowSample(t: 0, weight: 0, flow: 0));
    _series.add(
      TimeSeriesSample(
        timestamp: started,
        elapsed: 0,
        weight: 0,
        state: ExtractionState.idle,
        source: _source,
      ),
    );
    _recomputeAnalysis();
    voice?.resetShot();
    if (_haptics) HapticFeedback.mediumImpact();
    _startShotTicker();
    notifyListeners();
  }

  void _clearRun() {
    _curve.clear();
    _series.clear();
    _pressureReadings.clear();
    _startedAtWall = null;
    _firstDripAtWall = null;
    _completedAtWall = null;
    _yield = 0;
    _peakFlow = 0;
    _smoothedFlow = 0;
    _firstDrop = 0;
    _firstDripWeight = null;
    _preInfusionSeconds = 0;
    _lastWeight = null;
    _lastAt = null;
    _lastSampleAt = null;
    _targetReached = false;
    _isDemoShot = false;
    _lastShot = null;
    _autoStillTicks = 0;
    _autoStopRefWeight = 0;
    _autoLastGainTotal = 0;
    _autoEndTotal = null;
    _detector.reset();
  }

  void _startPhaseTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (_disposed) return;
      if (_phase == BrewPhase.armed) {
        final t = _phaseWatch.elapsedMicroseconds / 1000000.0;
        if (t >= armPrepSeconds) {
          _phase = BrewPhase.countdown;
          if (_haptics) HapticFeedback.selectionClick();
          notifyListeners();
        }
      } else if (_phase == BrewPhase.countdown) {
        final t = _phaseWatch.elapsedMicroseconds / 1000000.0;
        if (t >= armPrepSeconds + _countdownSeconds) {
          _beginPreInfusion();
        } else {
          notifyListeners();
        }
      }
    });
  }

  void _beginPreInfusion() {
    _ticker?.cancel();
    _ticker = null;
    _phaseWatch.stop();
    _clearRun();
    if (scale.isDemo) scale.startDemoShot(target);
    _phase = BrewPhase.preInfusion;
    _paused = false;
    _scaleLost = false;
    _isDemoShot = scale.isDemo;
    _preInfusionSeconds = 0;
    final wallA = DateTime.now();
    _startedAtWall = wallA; // A
    _firstDripAtWall = null;
    _completedAtWall = null;
    _baseline = _scaleAvailable ? scale.grams : 0.0;
    _detector.reset();
    _detector.update(_baseline, at: wallA, stable: scale.stable);
    _watch
      ..reset()
      ..start();
    _curve.add(const FlowSample(t: 0, weight: 0, flow: 0));
    _series.add(
      TimeSeriesSample(
        timestamp: wallA,
        elapsed: 0,
        weight: 0,
        state: ExtractionState.idle,
        source: _source,
      ),
    );
    _recomputeAnalysis();
    voice?.onShotEvent(VoiceEvent.preInfusion);
    if (_haptics) HapticFeedback.mediumImpact();
    _startShotTicker();
    notifyListeners();
  }

  void _beginExtraction(double baseline, ScaleReading reading) {
    final b = _totalNow(); // B-A on the monotonic shot clock
    _phase = BrewPhase.extraction;
    _preInfusionSeconds = b;
    _firstDrop = b;
    _firstDripWeight = math.max(0.0, reading.grams - baseline);
    _firstDripAtWall = DateTime.now(); // B
    _baseline = baseline;
    _lastWeight = null;
    _lastAt = null;
    _lastSampleAt = null;
    _smoothedFlow = 0;
    _peakFlow = 0;
    _autoStillTicks = 0;
    _autoStopRefWeight = 0;
    _autoLastGainTotal = _totalNow();
    _autoEndTotal = null;
    voice?.onShotEvent(VoiceEvent.firstDrip);
    if (_haptics) HapticFeedback.mediumImpact();
    // Count the reading that triggered detection as the first extraction
    // sample so no coffee weight is lost.
    _ingest(reading);
    notifyListeners();
  }

  void _startShotTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (_phase != BrewPhase.preInfusion &&
          _phase != BrewPhase.extraction) {
        return;
      }
      if (_phase == BrewPhase.extraction && !_paused) {
        if (_trackAutoStop()) return;
      }
      if (!_paused) notifyListeners();
    });
  }

  /// Stops the shot once the flow has visibly ended. Returns true when a stop
  /// was requested, and false while coffee is still arriving.
  bool _trackAutoStop() {
    if (!_autoFinish) {
      _autoStillTicks = 0;
      return false;
    }

    final total = _totalNow();
    final extraction = math.max(0.0, total - _preInfusionSeconds);
    final change = _yield - _autoStopRefWeight;
    if (change.abs() >= _stillGainGrams) {
      _autoStopRefWeight = _yield;
      _autoStillTicks = 0;
      _autoLastGainTotal = total;
      return false;
    }

    _autoStillTicks++;
    if (_autoStillTicks < _stillTicksStop) return false;
    if (extraction < _minSavedExtractionSeconds - 0.01) return false;
    // Record the shot at the last real weight gain, not 3 seconds later when
    // the stopped flow was confirmed.
    _autoEndTotal = _autoLastGainTotal > _preInfusionSeconds
        ? _autoLastGainTotal
        : null;
    unawaited(stop());
    return true;
  }

  void pause() {
    if (_phase != BrewPhase.extraction || _paused) return;
    _ticker?.cancel();
    _ticker = null;
    _watch.stop();
    _paused = true;
    _smoothedFlow = 0;
    _autoStillTicks = 0;
    _autoEndTotal = null;
    // Drop the flow baseline so resuming does not count the paused gap as
    // instantaneous flow.
    _lastAt = null;
    _lastWeight = null;
    _lastSampleAt = null;
    if (scale.isDemo) scale.pauseDemoShot();
    if (_haptics) HapticFeedback.selectionClick();
    notifyListeners();
  }

  void resume() {
    if (_phase != BrewPhase.extraction || !_paused) return;
    if (!_scaleAvailable) {
      _scaleLost = true;
      notifyListeners();
      return;
    }
    _paused = false;
    _scaleLost = false;
    _autoStopRefWeight = _yield;
    _autoStillTicks = 0;
    _autoLastGainTotal = _totalNow();
    _autoEndTotal = null;
    _lastAt = null;
    _lastWeight = null;
    _lastSampleAt = null;
    _watch.start();
    _startShotTicker();
    if (scale.isDemo) scale.resumeDemoShot();
    if (_haptics) HapticFeedback.lightImpact();
    notifyListeners();
  }

  void _onScaleChanged() {
    if (_disposed) return;
    if (!_scaleAvailable) {
      if (_phase == BrewPhase.armed ||
          _phase == BrewPhase.countdown ||
          _phase == BrewPhase.preInfusion) {
        // No reliable scale data means no valid first-drip detection: cancel
        // instead of waiting forever or inventing flow. Keep the lost flag so
        // the UI clearly reports the disconnect.
        _cancelInternal(keepScaleLost: true);
        return;
      }
      if (_phase == BrewPhase.extraction && !_paused) {
        pause();
        _scaleLost = true;
        notifyListeners();
      } else if (_phase == BrewPhase.extraction && _paused && !_scaleLost) {
        _scaleLost = true;
        notifyListeners();
      }
      return;
    }
    if (_scaleLost) {
      _scaleLost = false;
      notifyListeners();
    }
  }

  void _cancelInternal({required bool keepScaleLost}) {
    _ticker?.cancel();
    _ticker = null;
    _phaseWatch
      ..stop()
      ..reset();
    _watch
      ..stop()
      ..reset();
    _phase = BrewPhase.idle;
    _paused = false;
    _scaleLost = keepScaleLost;
    if (scale.isDemo) scale.stopDemoShot();
    ownership?.release(ScaleOwner.espressoShot);
    voice?.resetShot();
    _clearRun();
    _recomputeAnalysis();
    if (_haptics) HapticFeedback.selectionClick();
    notifyListeners();
  }

  void _onReading(ScaleReading reading) {
    if (reading.unitChanged) return;
    // Only real Bluetooth scale data (or the explicitly simulated demo scale)
    // while connected may drive detection or the shot.
    if (!_scaleAvailable) return;
    if (_phase == BrewPhase.preInfusion) {
      if (_paused) return;
      final detectedBaseline = _detector.update(
        reading.grams,
        at: reading.timestamp,
        stable: reading.stable,
      );
      if (detectedBaseline != null) {
        _beginExtraction(detectedBaseline, reading);
        return;
      }
      // Record real pre-infusion weight samples on the shared shot timeline
      // so the live multi-series graph draws from T0 onward without gaps or
      // invented values. Flow stays zero until extraction begins.
      final activeBaseline = _detector.baseline ?? _baseline;
      final total = _totalNow();
      final relWeight = math.max(0.0, reading.grams - activeBaseline);
      if (_series.isEmpty || total - _series.last.elapsed >= 0.095) {
        _appendSeriesSample(
          TimeSeriesSample(
            timestamp: reading.timestamp,
            elapsed: total,
            weight: relWeight,
            pressure: _pressureNear(total),
            state: ExtractionState.idle,
            source: _source,
          ),
        );
        _recomputeAnalysis();
        notifyListeners();
      }
      return;
    }
    if (_phase != BrewPhase.extraction || _paused) return;
    _ingest(reading);
  }

  void _ingest(ScaleReading reading) {
    final now = reading.timestamp;
    final total = _totalNow();
    final extraction = math.max(0.0, total - _preInfusionSeconds);
    final weight = math.max(0.0, reading.grams - _baseline);

    if (_lastAt != null && _lastWeight != null) {
      final rawDt = now.difference(_lastAt!).inMilliseconds / 1000.0;
      if (rawDt > 0.01) {
        final dt = rawDt.clamp(0.03, 0.5);
        final dw = math.max(0.0, weight - _lastWeight!);
        // A bump, cup movement or a burst packet must not launch the chart
        // into space. Real espresso stays well below this ceiling.
        final instant = math.min(dw / dt, 12.0);
        _smoothedFlow += (instant - _smoothedFlow) * 0.22;
        if (_smoothedFlow < 0) _smoothedFlow = 0;
        _peakFlow = math.max(_peakFlow, _smoothedFlow);
      }
    }

    _lastWeight = weight;
    _lastAt = now;
    _yield = weight;

    final sampleDue =
        _lastSampleAt == null ||
        now.difference(_lastSampleAt!).inMilliseconds >= 110;
    if (sampleDue) {
      _lastSampleAt = now;
      _curve.add(FlowSample(t: total, weight: weight, flow: _smoothedFlow));
    }

    // Timestamped time-series sample, throttled to ~10 Hz by the shot clock.
    if (_series.isEmpty || total - _series.last.elapsed >= 0.08) {
      _appendSeriesSample(
        TimeSeriesSample(
          timestamp: reading.timestamp,
          elapsed: total,
          weight: weight,
          pressure: _pressureNear(total),
          state: ExtractionState.idle,
          source: _source,
        ),
      );
    }
    _recomputeAnalysis();

    if (!_targetReached && target > 0 && weight >= target - 0.25) {
      _targetReached = true;
      if (_haptics) {
        HapticFeedback.heavyImpact();
        SystemSound.play(SystemSoundType.alert);
      }
    }

    if (_autoStop && target > 0 && weight >= target && extraction > 2.0) {
      unawaited(stop());
    }
  }

  Future<void> stop() async {
    // STOP before the first drip (or during armed/countdown) cancels the run
    // and never saves a shot.
    if (_phase == BrewPhase.armed ||
        _phase == BrewPhase.countdown ||
        _phase == BrewPhase.preInfusion) {
      cancel();
      return;
    }
    if (_phase != BrewPhase.extraction) return;

    _ticker?.cancel();
    _ticker = null;
    _watch.stop();
    _paused = false;
    _autoStillTicks = 0;

    final preInfusion = _preInfusionSeconds;
    final autoTotal = _autoEndTotal;
    _autoEndTotal = null;
    final rawTotal = autoTotal != null && autoTotal >= preInfusion
        ? autoTotal
        : _totalNow();
    final totalEnd = math.max(preInfusion, rawTotal);
    final extractionDuration = math.max(0.0, totalEnd - preInfusion);
    final finalYield = math.max(0.0, _yield);

    if (finalYield < _minSavedYieldGrams ||
        extractionDuration < _minSavedExtractionSeconds - 0.01) {
      // Not enough real coffee to record a completed shot; discard silently.
      _phase = BrewPhase.idle;
      _scaleLost = false;
      if (scale.isDemo) scale.stopDemoShot();
      ownership?.release(ScaleOwner.espressoShot);
      voice?.resetShot();
      _clearRun();
      _recomputeAnalysis();
      notifyListeners();
      return;
    }

    final completedAt = DateTime.now(); // C wall clock
    _phase = BrewPhase.completed;
    _scaleLost = false;
    _completedAtWall = completedAt;
    if (scale.isDemo) scale.stopDemoShot();
    ownership?.release(ScaleOwner.espressoShot);

    final duration = math.max(0.1, extractionDuration);
    _curve.add(
      FlowSample(t: totalEnd, weight: finalYield, flow: _smoothedFlow),
    );
    final finalSamples = _series
        .where((sample) => sample.elapsed <= totalEnd + 1e-6)
        .toList();
    final lastKept = finalSamples.isEmpty ? null : finalSamples.last;
    if (lastKept != null && totalEnd - lastKept.elapsed <= 0.02) {
      finalSamples[finalSamples.length - 1] = TimeSeriesSample(
        timestamp: lastKept.timestamp,
        elapsed: totalEnd,
        weight: finalYield,
        pressure: _pressureNear(totalEnd) ?? lastKept.pressure,
        state: lastKept.state,
        source: lastKept.source,
      );
    } else {
      final wallStart = _startedAtWall ?? completedAt;
      final timestamp = wallStart.add(
        Duration(microseconds: (totalEnd * 1000000).round()),
      );
      finalSamples.add(
        TimeSeriesSample(
          timestamp: timestamp,
          elapsed: totalEnd,
          weight: finalYield,
          pressure: _pressureNear(totalEnd),
          state: ExtractionState.idle,
          source: lastKept?.source ?? _source,
        ),
      );
    }
    final finalAnalysis = ExtractionAnalyzer.analyze(
      series: finalSamples,
      profile: _profile,
      flowWindowSeconds: _flowWindow,
      finished: true,
    );
    final labeledFinal = finalAnalysis.labeledSeries();
    final savedSeries = simplifyTimeSeries(labeledFinal, maxPoints: 240);
    final avgFlow = finalYield / duration;
    final firstDrop = _firstDrop > 0 ? _firstDrop : preInfusion;
    final shot = Shot(
      id: '${completedAt.microsecondsSinceEpoch}',
      date: completedAt,
      dose: _dose,
      yieldGrams: finalYield,
      duration: duration, // C - B (extraction)
      ratio: finalYield / _dose,
      avgFlow: avgFlow,
      peakFlow: math.max(_peakFlow, avgFlow),
      firstDrop: firstDrop,
      preinfusion: firstDrop,
      preInfusionSeconds: preInfusion, // T1 - T0
      firstDripWeight: _firstDripWeight,
      countdownSeconds: _countdownSeconds,
      scaleName: _isDemoShot ? 'Demo scale' : scale.deviceName,
      scaleId: _isDemoShot ? null : scale.boundDeviceId,
      startedAt: _startedAtWall,
      firstDripAt: _firstDripAtWall,
      completedAt: _completedAtWall,
      diagnosis: Shot.classify(
        dose: _dose,
        yieldGrams: finalYield,
        duration: duration,
        avgFlow: avgFlow,
      ),
      target: target,
      curve: Shot.simplifyCurve(_curve),
      timeSeries: savedSeries,
      demo: _isDemoShot,
    );

    _series
      ..clear()
      ..addAll(finalSamples);
    _analysis = finalAnalysis;
    _labeledSeries = labeledFinal;
    _pressureReadings.clear();
    _lastShot = shot;
    _smoothedFlow = 0;
    voice?.onShotEvent(VoiceEvent.stop);
    if (_haptics) HapticFeedback.lightImpact();
    notifyListeners();

    await repository.add(shot);
    if (_disposed) return;
    voice?.onShotEvent(VoiceEvent.saved);
    if (!_finishedController.isClosed) {
      _finishedController.add(shot);
    }
  }

  void reset() {
    _ticker?.cancel();
    _ticker = null;
    _phaseWatch
      ..stop()
      ..reset();
    _watch
      ..stop()
      ..reset();
    _phase = BrewPhase.idle;
    _paused = false;
    _scaleLost = false;
    if (scale.isDemo) scale.enableDemo();
    ownership?.release(ScaleOwner.espressoShot);
    voice?.resetShot();
    _clearRun();
    _recomputeAnalysis();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _watch.stop();
    _phaseWatch.stop();
    ownership?.release(ScaleOwner.espressoShot);
    scale.removeListener(_onScaleChanged);
    _scaleSub?.cancel();
    _pressureSub?.cancel();
    _finishedController.close();
    super.dispose();
  }
}
