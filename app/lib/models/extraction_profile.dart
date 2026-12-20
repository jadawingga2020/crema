import 'dart:convert';
import 'dart:math' as math;

import 'time_series.dart';

/// User-editable expectations for one extraction phase.
///
/// [minSeconds] and [maxSeconds] are the expected duration window. The unit of
/// [target] depends on the phase:
/// - pre-infusion: weight at the end of the phase (g)
/// - pressure build-up: flow rate to reach (g/s)
/// - main extraction: target flow rate (g/s)
/// - declining flow: flow rate below which the decline starts (g/s)
/// - complete: final yield (g)
class PhaseConfig {
  const PhaseConfig({
    required this.minSeconds,
    required this.maxSeconds,
    required this.target,
  });

  final double minSeconds;
  final double maxSeconds;
  final double target;

  bool durationInWindow(double seconds) =>
      seconds >= minSeconds - 0.0001 && seconds <= maxSeconds + 0.0001;

  PhaseConfig copyWith({double? minSeconds, double? maxSeconds, double? target}) {
    return PhaseConfig(
      minSeconds: minSeconds ?? this.minSeconds,
      maxSeconds: maxSeconds ?? this.maxSeconds,
      target: target ?? this.target,
    );
  }

  Map<String, dynamic> toJson() => {
        'min': _r(minSeconds, 2),
        'max': _r(maxSeconds, 2),
        'target': _r(target, 2),
      };

  factory PhaseConfig.fromJson(dynamic json, PhaseConfig fallback) {
    if (json is! Map) return fallback;
    return PhaseConfig(
      minSeconds: _d(json['min']) ?? fallback.minSeconds,
      maxSeconds: _d(json['max']) ?? fallback.maxSeconds,
      target: _d(json['target']) ?? fallback.target,
    );
  }

  static double _r(double value, int digits) {
    if (!value.isFinite) return 0;
    var scale = 1.0;
    for (var i = 0; i < digits; i++) {
      scale *= 10;
    }
    return (value * scale).roundToDouble() / scale;
  }

  static double? _d(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value');
  }
}

/// The five-phase extraction profile configured by the user.
class ExtractionProfile {
  const ExtractionProfile({
    required this.preInfusion,
    required this.pressureBuildUp,
    required this.mainExtraction,
    required this.decliningFlow,
    required this.complete,
  });

  static const defaults = ExtractionProfile(
    preInfusion: PhaseConfig(minSeconds: 1.0, maxSeconds: 3.5, target: 1.0),
    pressureBuildUp:
        PhaseConfig(minSeconds: 0.6, maxSeconds: 2.5, target: 1.70),
    mainExtraction:
        PhaseConfig(minSeconds: 10.0, maxSeconds: 22.0, target: 2.00),
    decliningFlow:
        PhaseConfig(minSeconds: 1.5, maxSeconds: 7.0, target: 1.65),
    complete: PhaseConfig(minSeconds: 18.0, maxSeconds: 35.0, target: 36.0),
  );

  final PhaseConfig preInfusion;
  final PhaseConfig pressureBuildUp;
  final PhaseConfig mainExtraction;
  final PhaseConfig decliningFlow;
  final PhaseConfig complete;

  ExtractionProfile copyWith({
    PhaseConfig? preInfusion,
    PhaseConfig? pressureBuildUp,
    PhaseConfig? mainExtraction,
    PhaseConfig? decliningFlow,
    PhaseConfig? complete,
  }) {
    return ExtractionProfile(
      preInfusion: preInfusion ?? this.preInfusion,
      pressureBuildUp: pressureBuildUp ?? this.pressureBuildUp,
      mainExtraction: mainExtraction ?? this.mainExtraction,
      decliningFlow: decliningFlow ?? this.decliningFlow,
      complete: complete ?? this.complete,
    ).sanitized();
  }

  PhaseConfig configFor(ExtractionState phase) {
    switch (phase) {
      case ExtractionState.preInfusion:
        return preInfusion;
      case ExtractionState.pressureBuildUp:
        return pressureBuildUp;
      case ExtractionState.mainExtraction:
        return mainExtraction;
      case ExtractionState.decliningFlow:
        return decliningFlow;
      case ExtractionState.complete:
        return complete;
      case ExtractionState.idle:
        return preInfusion;
    }
  }

  ExtractionProfile copyWithPhase(ExtractionState phase, PhaseConfig config) {
    return ExtractionProfile(
      preInfusion:
          phase == ExtractionState.preInfusion ? config : preInfusion,
      pressureBuildUp: phase == ExtractionState.pressureBuildUp
          ? config
          : pressureBuildUp,
      mainExtraction:
          phase == ExtractionState.mainExtraction ? config : mainExtraction,
      decliningFlow:
          phase == ExtractionState.decliningFlow ? config : decliningFlow,
      complete: phase == ExtractionState.complete ? config : complete,
    ).sanitized();
  }

  /// Clamps values to sensible ranges, keeps windows ordered, and makes sure
  /// the decline threshold sits below the flow reached during build-up so the
  /// main extraction can exist.
  ExtractionProfile sanitized() {
    final pre = _window(preInfusion, minLimit: 0.25, maxLimit: 20, targetMin: 0.25, targetMax: 12);
    var build = _window(pressureBuildUp, minLimit: 0.2, maxLimit: 20, targetMin: 0.5, targetMax: 7);
    var decline = _window(decliningFlow, minLimit: 0.25, maxLimit: 40, targetMin: 0.2, targetMax: 6);
    final main = _window(mainExtraction, minLimit: 1.0, maxLimit: 120, targetMin: 0.5, targetMax: 8);
    final done = _window(complete, minLimit: 1.0, maxLimit: 240, targetMin: 5.0, targetMax: 120);
    if (decline.target >= build.target) {
      // Keep at least a small main-extraction window between the two flow
      // thresholds instead of silently breaking phase detection.
      if (build.target >= 6.5) {
        decline = decline.copyWith(target: math.max(0.2, build.target - 0.1));
      } else {
        build = build.copyWith(target: math.min(7.0, decline.target + 0.1));
      }
    }
    return ExtractionProfile(
      preInfusion: pre,
      pressureBuildUp: build,
      mainExtraction: main,
      decliningFlow: decline,
      complete: done,
    );
  }

  static PhaseConfig _window(
    PhaseConfig c, {
    required double minLimit,
    required double maxLimit,
    required double targetMin,
    required double targetMax,
  }) {
    var minS = _clamp(c.minSeconds.isFinite ? c.minSeconds : minLimit, minLimit, maxLimit);
    var maxS = _clamp(c.maxSeconds.isFinite ? c.maxSeconds : minS, minLimit, maxLimit);
    if (maxS < minS) {
      final pivot = minS;
      minS = maxS;
      maxS = pivot;
    }
    final target = _clamp(
      c.target.isFinite ? c.target : targetMin,
      targetMin,
      targetMax,
    );
    return PhaseConfig(
      minSeconds: _round(minS, 2),
      maxSeconds: _round(maxS, 2),
      target: _round(target, 2),
    );
  }

  Map<String, dynamic> toJson() => {
        'preInfusion': preInfusion.toJson(),
        'pressureBuildUp': pressureBuildUp.toJson(),
        'mainExtraction': mainExtraction.toJson(),
        'decliningFlow': decliningFlow.toJson(),
        'complete': complete.toJson(),
      };

  String toJsonString() => jsonEncode(toJson());

  factory ExtractionProfile.fromJson(dynamic json) {
    if (json is! Map) return defaults;
    final fallback = defaults;
    return ExtractionProfile(
      preInfusion: PhaseConfig.fromJson(json['preInfusion'], fallback.preInfusion),
      pressureBuildUp:
          PhaseConfig.fromJson(json['pressureBuildUp'], fallback.pressureBuildUp),
      mainExtraction:
          PhaseConfig.fromJson(json['mainExtraction'], fallback.mainExtraction),
      decliningFlow:
          PhaseConfig.fromJson(json['decliningFlow'], fallback.decliningFlow),
      complete: PhaseConfig.fromJson(json['complete'], fallback.complete),
    ).sanitized();
  }

  static ExtractionProfile fromJsonString(String? value) {
    if (value == null || value.isEmpty) return defaults;
    try {
      return ExtractionProfile.fromJson(jsonDecode(value));
    } catch (_) {
      return defaults;
    }
  }

  static double _clamp(double value, double min, double max) =>
      math.min(max, math.max(min, value));

  static double _round(double value, int digits) {
    var scale = 1.0;
    for (var i = 0; i < digits; i++) {
      scale *= 10;
    }
    return (value * scale).roundToDouble() / scale;
  }
}
