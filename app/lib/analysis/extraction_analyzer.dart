import 'dart:math' as math;

import '../models/extraction_profile.dart';
import '../models/shot.dart';
import '../models/time_series.dart';
import 'flow_rate_calculator.dart';

/// Evaluation verdict for one extraction phase.
enum PhaseVerdict {
  /// The phase has not finished yet in a live shot.
  pending,

  /// The phase was confirmed by measured data and met its window and target.
  onTarget,

  /// The phase was confirmed by measured data but missed its window or target.
  offTarget,

  /// The shot finished without enough measured evidence to confirm this phase.
  unconfirmed,
}

/// Kind of marker drawn on the extraction graph.
enum ExtractionMarkerKind { phaseBoundary, criticalPhase }

/// A time marker derived from measured phase boundaries or target misses.
class ExtractionMarker {
  const ExtractionMarker({
    required this.time,
    required this.kind,
    required this.phase,
    required this.critical,
  });

  final double time;
  final ExtractionMarkerKind kind;
  final ExtractionState phase;
  final bool critical;
}

/// Result of profiling one phase from a time-series.
class PhaseResult {
  const PhaseResult({
    required this.phase,
    required this.confirmed,
    required this.inProgress,
    required this.start,
    required this.end,
    required this.duration,
    required this.actualTarget,
    required this.verdict,
    required this.durationInWindow,
    required this.targetMet,
  });

  final ExtractionState phase;

  /// True when the measured weight/flow data confirms this phase (or its
  /// start boundary, for a phase currently in progress live).
  final bool confirmed;

  /// True while the phase is still running in a live, unfinished shot.
  final bool inProgress;

  final double? start;
  final double? end;

  /// Measured duration in seconds, or null when unsupported/unconfirmed.
  final double? duration;

  /// Measured value for the phase's target metric. Unit depends on phase:
  /// weight (g), flow (g/s), or yield (g).
  final double? actualTarget;

  final PhaseVerdict verdict;
  final bool durationInWindow;
  final bool targetMet;

  bool get isFinishedPhase => confirmed && !inProgress;
}

/// Professional shot metrics. Every value is nullable and stays null when the
/// available data cannot support it; the UI shows a clear placeholder instead.
class ExtractionMetrics {
  const ExtractionMetrics({
    required this.extractionTime,
    required this.dose,
    required this.yieldGrams,
    required this.brewRatio,
    required this.averageFlow,
    required this.peakFlow,
    required this.pressure,
    required this.preInfusionDuration,
    required this.brewingDuration,
    required this.source,
  });

  /// Total shot timer duration, seconds.
  final double? extractionTime;

  /// Dry coffee dose, grams.
  final double? dose;

  /// Final measured coffee weight, grams.
  final double? yieldGrams;

  /// Yield / dose ratio, displayed as 1:x by the UI.
  final double? brewRatio;

  /// Average flow rate, g/s.
  final double? averageFlow;

  /// Peak flow rate from the derived dW/dt window, g/s.
  final double? peakFlow;

  /// Average measured pressure in bar. Null when no pressure sensor supplied
  /// readings; never estimated from flow or time.
  final double? pressure;

  /// Confirmed pre-infusion duration, seconds.
  final double? preInfusionDuration;

  /// Time from the confirmed end of pre-infusion to the latest measured
  /// evidence, seconds.
  final double? brewingDuration;

  /// Source of the samples in this shot.
  final DataSource? source;

  factory ExtractionMetrics.fromAnalysis(
    ExtractionAnalysis analysis, {
    required double dose,
  }) {
    final series = analysis.series;
    final hasSeries = series.length >= 2;
    final elapsed = hasSeries && analysis.maxTime > 0 ? analysis.maxTime : null;
    final yieldGrams = hasSeries ? series.last.weight : null;
    final validDose = dose.isFinite && dose > 0 ? dose : null;
    final averageFlow = elapsed != null && elapsed > 0 && yieldGrams != null
        ? yieldGrams / elapsed
        : null;
    final peakFlow = hasSeries && analysis.flows.isNotEmpty
        ? analysis.flows.reduce(math.max)
        : null;
    final pre = analysis.phaseResult(ExtractionState.preInfusion);
    final preDuration = pre.confirmed && pre.end != null ? pre.duration : null;
    final preEnd = pre.end;
    final brewingDuration = preDuration != null &&
            preEnd != null &&
            hasSeries &&
            analysis.maxTime - preEnd > 0.0001
        ? analysis.maxTime - preEnd
        : null;
    return ExtractionMetrics(
      extractionTime: elapsed,
      dose: validDose,
      yieldGrams: yieldGrams,
      brewRatio: validDose != null && yieldGrams != null
          ? yieldGrams / validDose
          : null,
      averageFlow: averageFlow,
      peakFlow: peakFlow,
      pressure: analysis.averagePressure,
      preInfusionDuration: preDuration,
      brewingDuration: brewingDuration,
      source: series.isNotEmpty ? series.last.source : null,
    );
  }
}

/// Complete analysis of one shot's time-series with the active profile and flow
/// window: derived flow curve, confirmed phases, markers and metrics.
class ExtractionAnalysis {
  const ExtractionAnalysis({
    required this.series,
    required this.flows,
    required this.profile,
    required this.flowWindowSeconds,
    required this.finished,
    required this.phases,
    required this.activePhase,
    required this.firstCoffeeTime,
    required this.peakFlow,
    required this.peakFlowTime,
    required this.averagePressure,
    required this.pressureSampleCount,
    required this.markers,
  });

  final List<TimeSeriesSample> series;

  /// Flow rate derived from weight with [flowWindowSeconds], aligned with
  /// [series].
  final List<double> flows;
  final ExtractionProfile profile;
  final double flowWindowSeconds;
  final bool finished;
  final List<PhaseResult> phases;

  /// Data-driven current phase. Idle when there is no shot data.
  final ExtractionState activePhase;
  final double? firstCoffeeTime;
  final double peakFlow;
  final double? peakFlowTime;
  final double? averagePressure;
  final int pressureSampleCount;
  final List<ExtractionMarker> markers;

  bool get isEmpty => series.isEmpty;
  double get maxTime => series.isEmpty ? 0 : series.last.elapsed;
  double get finalWeight => series.isEmpty ? 0 : series.last.weight;
  DataSource? get source => series.isEmpty ? null : series.last.source;
  bool get hasPressure => averagePressure != null;
  bool get hasMotion => series.length >= 2 && maxTime > 0;

  PhaseResult phaseResult(ExtractionState phase) {
    for (final p in phases) {
      if (p.phase == phase) return p;
    }
    return PhaseResult(
      phase: phase,
      confirmed: false,
      inProgress: false,
      start: null,
      end: null,
      duration: null,
      actualTarget: null,
      verdict: finished ? PhaseVerdict.unconfirmed : PhaseVerdict.pending,
      durationInWindow: false,
      targetMet: false,
    );
  }

  PhaseResult get preInfusion => phaseResult(ExtractionState.preInfusion);
  PhaseResult get pressureBuildUp =>
      phaseResult(ExtractionState.pressureBuildUp);
  PhaseResult get mainExtraction =>
      phaseResult(ExtractionState.mainExtraction);
  PhaseResult get decliningFlow => phaseResult(ExtractionState.decliningFlow);
  PhaseResult get complete => phaseResult(ExtractionState.complete);

  /// Target band for the flow graph: ±15% around the main target flow.
  ({double low, double high}) get flowTargetBand {
    final target = profile.mainExtraction.target;
    return (low: target * 0.85, high: target * 1.15);
  }

  /// Target band for the weight graph around the profile's final yield.
  ({double low, double high}) get weightTargetBand {
    final target = profile.complete.target;
    final tolerance = math.max(0.5, target * 0.05);
    return (low: math.max(0, target - tolerance), high: target + tolerance);
  }

  ExtractionMetrics metrics({required double dose}) =>
      ExtractionMetrics.fromAnalysis(this, dose: dose);

  /// Copies the analysed series with the derived flow and the extraction phase
  /// that measured data supports at each timestamp. Labels come only from
  /// confirmed or in-progress phases; samples outside them stay
  /// [ExtractionState.idle] rather than being assigned by the timer.
  List<TimeSeriesSample> labeledSeries() {
    final count = series.length;
    if (count == 0) return const [];
    final endTime = maxTime;
    final intervals = <({
      ExtractionState phase,
      double start,
      double end,
      bool inclusiveEnd,
    })>[];
    for (final p in phases) {
      if (p.phase == ExtractionState.complete) continue;
      if (!(p.confirmed || p.inProgress)) continue;
      final start = p.start;
      if (start == null) continue;
      final end = p.end ?? (p.inProgress ? endTime : null);
      if (end == null) continue;
      intervals.add((
        phase: p.phase,
        start: start,
        end: end,
        inclusiveEnd: p.inProgress,
      ));
    }
    final out = <TimeSeriesSample>[];
    for (var i = 0; i < count; i++) {
      final sample = series[i];
      var state = ExtractionState.idle;
      if (finished && i == count - 1 && complete.confirmed) {
        state = ExtractionState.complete;
      } else {
        for (final interval in intervals) {
          final afterStart = sample.elapsed >= interval.start - 1e-6;
          final beforeEnd = interval.inclusiveEnd
              ? sample.elapsed <= interval.end + 1e-6
              : sample.elapsed < interval.end - 1e-9;
          if (afterStart && beforeEnd) {
            state = interval.phase;
            break;
          }
        }
        if (!finished &&
            i == count - 1 &&
            state == ExtractionState.idle &&
            activePhase != ExtractionState.idle) {
          state = activePhase;
        }
      }
      out.add(sample.copyWith(flowRate: flows[i], state: state));
    }
    return List.unmodifiable(out);
  }
}

/// Profiles a shot's time-series into the five extraction phases.
///
/// Boundaries are decided only from measured weight, derived flow and the
/// finished state. Timers alone never confirm a phase: if the supporting data
/// is missing, the phase stays unconfirmed. Pressure build-up is detected from
/// rising flow when no pressure sensor is connected, and UI copy explains that
/// it is inferred from flow rather than claiming a pressure measurement.
abstract class ExtractionAnalyzer {
  static const double coffeeEvidenceGrams = 0.3;
  static const double mainFlowTolerance = 0.15;

  static ExtractionAnalysis analyze({
    required List<TimeSeriesSample> series,
    required ExtractionProfile profile,
    double flowWindowSeconds = FlowRateCalculator.defaultWindowSeconds,
    bool finished = false,
  }) {
    final window = FlowRateCalculator.normalizeWindow(flowWindowSeconds);
    final safeProfile = profile.sanitized();
    final sorted = [...series]..sort((a, b) => a.elapsed.compareTo(b.elapsed));
    final n = sorted.length;
    final flows = FlowRateCalculator.forSeries(sorted, window);
    final times = [for (final s in sorted) s.elapsed];
    final weights = [for (final s in sorted) s.weight];
    final lastT = n == 0 ? 0.0 : times.last;
    final lastW = n == 0 ? 0.0 : weights.last;
    final lastFlow = n == 0 ? 0.0 : flows.last;

    final preCfg = safeProfile.preInfusion;
    final buildCfg = safeProfile.pressureBuildUp;
    final mainCfg = safeProfile.mainExtraction;
    final declineCfg = safeProfile.decliningFlow;
    final completeCfg = safeProfile.complete;
    final declineThreshold = declineCfg.target;

    // ---------------------------------------------------------- pre-infusion
    int? preEndIdx;
    var preConfirmed = false;
    var preInProgress = false;
    double? preStart = n > 0 ? 0 : null;
    double? preEnd;
    double? preDuration;
    double? preActual;
    var preDurationInWindow = false;
    var preTargetMet = false;
    var preVerdict = finished ? PhaseVerdict.unconfirmed : PhaseVerdict.pending;

    if (n > 0) {
      final idx = weights.indexWhere((w) => w >= preCfg.target);
      if (idx >= 0) {
        preConfirmed = true;
        preEndIdx = idx;
        preStart = 0;
        preEnd = times[idx];
        preDuration = math.max(0.0, preEnd);
        preActual = weights[idx];
        preTargetMet = true;
        preDurationInWindow = preCfg.durationInWindow(preDuration);
        preVerdict = preDurationInWindow
            ? PhaseVerdict.onTarget
            : PhaseVerdict.offTarget;
      } else if (!finished) {
        // Coffee may still be arriving; without reaching the weight target the
        // phase cannot be confirmed yet.
        preInProgress = true;
        preStart = 0;
        preDuration = lastT;
        preActual = lastW;
        preTargetMet = false;
        preDurationInWindow = preCfg.durationInWindow(lastT);
        preVerdict = PhaseVerdict.pending;
      } else {
        preStart = 0;
        preVerdict = PhaseVerdict.unconfirmed;
      }
    }

    // ------------------------------------------------------ pressure build-up
    int? buildEndIdx;
    var buildConfirmed = false;
    var buildInProgress = false;
    double? buildStart;
    double? buildEnd;
    double? buildDuration;
    double? buildActual;
    var buildDurationInWindow = false;
    var buildTargetMet = false;
    var buildVerdict = finished ? PhaseVerdict.unconfirmed : PhaseVerdict.pending;

    if (preConfirmed && preEndIdx != null) {
      buildStart = preEnd;
      int? idx;
      for (var i = preEndIdx + 1; i < n; i++) {
        if (flows[i] >= buildCfg.target) {
          idx = i;
          break;
        }
      }
      if (idx != null) {
        buildConfirmed = true;
        buildEndIdx = idx;
        buildEnd = times[idx];
        buildDuration = math.max(0.0, buildEnd - preEnd!);
        buildActual = flows[idx];
        buildTargetMet = true;
        buildDurationInWindow = buildCfg.durationInWindow(buildDuration);
        buildVerdict = buildDurationInWindow
            ? PhaseVerdict.onTarget
            : PhaseVerdict.offTarget;
      } else if (!finished) {
        buildConfirmed = true;
        buildInProgress = true;
        buildDuration = math.max(0.0, lastT - preEnd!);
        buildActual = lastFlow;
        buildTargetMet = lastFlow >= buildCfg.target;
        buildDurationInWindow = buildCfg.durationInWindow(buildDuration);
        buildVerdict = PhaseVerdict.pending;
      } else {
        // Started after pre-infusion but flow never reached the target.
        buildActual = _maxFlow(flows, preEndIdx + 1, n - 1);
        buildVerdict = PhaseVerdict.unconfirmed;
      }
    }

    // -------------------------------------------- main extraction / declining
    var mainConfirmed = false;
    var mainInProgress = false;
    double? mainStart;
    double? mainEnd;
    double? mainDuration;
    double? mainActual;
    var mainDurationInWindow = false;
    var mainTargetMet = false;
    var mainVerdict = finished ? PhaseVerdict.unconfirmed : PhaseVerdict.pending;

    var declineConfirmed = false;
    var declineInProgress = false;
    double? declineStart;
    double? declineEnd;
    double? declineDuration;
    double? declineActual;
    var declineDurationInWindow = false;
    var declineTargetMet = false;
    var declineVerdict =
        finished ? PhaseVerdict.unconfirmed : PhaseVerdict.pending;

    if (buildConfirmed && !buildInProgress && buildEndIdx != null) {
      mainStart = buildEnd;
      // Look for a sustained drop below the decline threshold. A single dip
      // is ignored, and while live we wait for the next sample before calling
      // the decline confirmed.
      int? d;
      for (var i = buildEndIdx + 1; i < n; i++) {
        if (flows[i] < declineThreshold) {
          final sustained = (i < n - 1 && flows[i + 1] < declineThreshold) ||
              (i == n - 1 && finished);
          if (sustained) {
            d = i;
            break;
          }
        }
      }

      if (d != null) {
        declineStart = times[d];
        // Main extraction runs from build-up end up to the decline start.
        if (times[d] - buildEnd! >= 0.049 || !finished) {
          mainConfirmed = true;
          mainEnd = times[d];
          mainDuration = math.max(0.0, mainEnd - buildEnd);
          mainActual = _meanFlow(flows, buildEndIdx, d - 1);
          mainTargetMet = mainActual != null &&
              (mainActual - mainCfg.target).abs() <=
                  mainCfg.target * mainFlowTolerance;
          mainDurationInWindow = mainCfg.durationInWindow(mainDuration);
          mainVerdict = mainDurationInWindow && mainTargetMet
              ? PhaseVerdict.onTarget
              : PhaseVerdict.offTarget;
        }

        // Declining flow starts at the confirmed drop and runs until the shot
        // ends. A live phase keeps its end open.
        declineStart = times[d];
        declineActual = flows[d];
        if (!finished) {
          declineConfirmed = true;
          declineInProgress = true;
          declineDuration = math.max(0.0, lastT - times[d]);
          declineTargetMet = flows[d] < declineThreshold;
          declineDurationInWindow = declineCfg.durationInWindow(declineDuration);
          declineVerdict = PhaseVerdict.pending;
        } else {
          final dur = math.max(0.0, lastT - times[d]);
          if (dur >= 0.049) {
            declineConfirmed = true;
            declineEnd = lastT;
            declineDuration = dur;
            declineTargetMet = flows[d] < declineThreshold;
            declineDurationInWindow = declineCfg.durationInWindow(dur);
            declineVerdict = declineDurationInWindow && declineTargetMet
                ? PhaseVerdict.onTarget
                : PhaseVerdict.offTarget;
          } else {
            // The shot ended on the same sample the flow dipped. There is not
            // enough measured evidence for a sustained declining phase.
            declineVerdict = PhaseVerdict.unconfirmed;
          }
        }
      } else {
        // Flow never fell below the decline threshold.
        final dur = math.max(0.0, lastT - buildEnd!);
        if (!finished) {
          mainConfirmed = true;
          mainInProgress = true;
          mainDuration = dur;
          mainActual = _meanFlow(flows, buildEndIdx, n - 1);
          mainTargetMet = mainActual != null &&
              (mainActual - mainCfg.target).abs() <=
                  mainCfg.target * mainFlowTolerance;
          mainDurationInWindow = mainCfg.durationInWindow(dur);
          mainVerdict = PhaseVerdict.pending;
        } else if (dur >= 0.049) {
          mainConfirmed = true;
          mainEnd = lastT;
          mainDuration = dur;
          mainActual = _meanFlow(flows, buildEndIdx, n - 1);
          mainTargetMet = mainActual != null &&
              (mainActual - mainCfg.target).abs() <=
                  mainCfg.target * mainFlowTolerance;
          mainDurationInWindow = mainCfg.durationInWindow(dur);
          mainVerdict = mainDurationInWindow && mainTargetMet
              ? PhaseVerdict.onTarget
              : PhaseVerdict.offTarget;
        }
        declineVerdict = finished ? PhaseVerdict.unconfirmed : PhaseVerdict.pending;
      }
    }

    // --------------------------------------------------------------- complete
    var completeConfirmed = false;
    double? completeEnd;
    double? completeDuration;
    double? completeActual;
    var completeDurationInWindow = false;
    var completeTargetMet = false;
    var completeVerdict =
        finished ? PhaseVerdict.unconfirmed : PhaseVerdict.pending;

    if (finished && n >= 2 && lastT > 0) {
      completeConfirmed = true;
      completeEnd = lastT;
      completeDuration = lastT;
      completeActual = lastW;
      completeDurationInWindow = completeCfg.durationInWindow(lastT);
      final tolerance = math.max(0.5, completeCfg.target * 0.05);
      completeTargetMet = (lastW - completeCfg.target).abs() <= tolerance;
      completeVerdict = completeDurationInWindow && completeTargetMet
          ? PhaseVerdict.onTarget
          : PhaseVerdict.offTarget;
    } else if (!finished) {
      completeActual = null;
      completeVerdict = PhaseVerdict.pending;
    } else {
      completeVerdict = PhaseVerdict.unconfirmed;
    }

    final phases = <PhaseResult>[
      PhaseResult(
        phase: ExtractionState.preInfusion,
        confirmed: preConfirmed,
        inProgress: preInProgress,
        start: preStart,
        end: preEnd,
        duration: preDuration,
        actualTarget: preActual,
        verdict: preVerdict,
        durationInWindow: preDurationInWindow,
        targetMet: preTargetMet,
      ),
      PhaseResult(
        phase: ExtractionState.pressureBuildUp,
        confirmed: buildConfirmed,
        inProgress: buildInProgress,
        start: buildStart,
        end: buildEnd,
        duration: buildDuration,
        actualTarget: buildActual,
        verdict: buildVerdict,
        durationInWindow: buildDurationInWindow,
        targetMet: buildTargetMet,
      ),
      PhaseResult(
        phase: ExtractionState.mainExtraction,
        confirmed: mainConfirmed,
        inProgress: mainInProgress,
        start: mainStart,
        end: mainEnd,
        duration: mainDuration,
        actualTarget: mainActual,
        verdict: mainVerdict,
        durationInWindow: mainDurationInWindow,
        targetMet: mainTargetMet,
      ),
      PhaseResult(
        phase: ExtractionState.decliningFlow,
        confirmed: declineConfirmed,
        inProgress: declineInProgress,
        start: declineStart,
        end: declineEnd,
        duration: declineDuration,
        actualTarget: declineActual,
        verdict: declineVerdict,
        durationInWindow: declineDurationInWindow,
        targetMet: declineTargetMet,
      ),
      PhaseResult(
        phase: ExtractionState.complete,
        confirmed: completeConfirmed,
        inProgress: false,
        start: completeConfirmed ? 0 : null,
        end: completeEnd,
        duration: completeDuration,
        actualTarget: completeActual,
        verdict: completeVerdict,
        durationInWindow: completeDurationInWindow,
        targetMet: completeTargetMet,
      ),
    ];

    ExtractionState activePhase;
    if (finished) {
      activePhase =
          completeConfirmed ? ExtractionState.complete : ExtractionState.idle;
    } else if (n == 0) {
      activePhase = ExtractionState.idle;
    } else if (declineConfirmed) {
      activePhase = ExtractionState.decliningFlow;
    } else if (mainConfirmed) {
      activePhase = ExtractionState.mainExtraction;
    } else if (buildConfirmed) {
      activePhase = ExtractionState.pressureBuildUp;
    } else {
      activePhase = ExtractionState.preInfusion;
    }

    // ------------------------------------------------------------- extra data
    double? firstCoffee;
    for (var i = 0; i < n; i++) {
      if (weights[i] >= coffeeEvidenceGrams) {
        firstCoffee = times[i];
        break;
      }
    }

    var peakFlow = 0.0;
    double? peakFlowTime;
    for (var i = 0; i < flows.length; i++) {
      if (flows[i] > peakFlow) {
        peakFlow = flows[i];
        peakFlowTime = times[i];
      }
    }
    var pressureSum = 0.0;
    var pressureCount = 0;
    for (final s in sorted) {
      final p = s.pressure;
      if (p != null && p.isFinite) {
        pressureSum += p;
        pressureCount++;
      }
    }

    final markers = <ExtractionMarker>[];
    if (n > 0) {
      for (final phase in phases) {
        if (phase.phase == ExtractionState.complete) continue;
        if (phase.confirmed && phase.start != null) {
          final atStart = phase.start!;
          if (phase.phase != ExtractionState.preInfusion &&
              atStart > 0.04 &&
              atStart < lastT - 0.04) {
            markers.add(ExtractionMarker(
              time: atStart,
              kind: ExtractionMarkerKind.phaseBoundary,
              phase: phase.phase,
              critical: false,
            ));
          }
        }
      }
      for (final phase in phases) {
        if (!phase.confirmed || phase.verdict != PhaseVerdict.offTarget) {
          continue;
        }
        double at;
        if (phase.phase == ExtractionState.complete) {
          at = lastT;
        } else if (phase.phase == ExtractionState.preInfusion) {
          at = phase.end ?? 0;
        } else {
          at = phase.start ?? phase.end ?? 0;
        }
        at = math.max(0.0, math.min(lastT, at));
        markers.add(ExtractionMarker(
          time: at,
          kind: ExtractionMarkerKind.criticalPhase,
          phase: phase.phase,
          critical: true,
        ));
      }
      markers.sort((a, b) {
        final t = a.time.compareTo(b.time);
        if (t != 0) return t;
        return a.critical == b.critical ? 0 : (a.critical ? 1 : -1);
      });
    }

    return ExtractionAnalysis(
      series: List.unmodifiable(sorted),
      flows: List.unmodifiable(flows),
      profile: safeProfile,
      flowWindowSeconds: window,
      finished: finished,
      phases: List.unmodifiable(phases),
      activePhase: activePhase,
      firstCoffeeTime: firstCoffee,
      peakFlow: peakFlow,
      peakFlowTime: peakFlowTime,
      averagePressure: pressureCount == 0 ? null : pressureSum / pressureCount,
      pressureSampleCount: pressureCount,
      markers: List.unmodifiable(markers),
    );
  }

  /// Convenience wrapper for a saved [Shot]. Legacy shots without a stored
  /// time-series are analysed from their recorded curve samples.
  static ExtractionAnalysis forShot(
    Shot shot, {
    required ExtractionProfile profile,
    double flowWindowSeconds = FlowRateCalculator.defaultWindowSeconds,
  }) {
    return analyze(
      series: shot.effectiveSeries,
      profile: profile,
      flowWindowSeconds: flowWindowSeconds,
      finished: true,
    );
  }

  static double? _meanFlow(List<double> flows, int start, int endInclusive) {
    if (start < 0 || endInclusive < start || start >= flows.length) return null;
    final safeEnd = math.min(endInclusive, flows.length - 1);
    var sum = 0.0;
    var count = 0;
    for (var i = start; i <= safeEnd; i++) {
      sum += flows[i];
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  static double? _maxFlow(List<double> flows, int start, int endInclusive) {
    if (start < 0 || endInclusive < start || start >= flows.length) return null;
    final safeEnd = math.min(endInclusive, flows.length - 1);
    var maxV = flows[start];
    for (var i = start + 1; i <= safeEnd; i++) {
      if (flows[i] > maxV) maxV = flows[i];
    }
    return maxV;
  }
}
