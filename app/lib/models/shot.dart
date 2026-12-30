import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'time_series.dart';

enum ShotDiagnosis {
  balanced(
    label: 'Balanced',
    headline: 'Beautifully balanced',
    advice: 'Keep this recipe. Pull it again and save it as your reference shot.',
    color: AppColors.good,
    icon: Icons.check_rounded,
  ),
  fast(
    label: 'Fast',
    headline: 'Ran a little fast',
    advice: 'Grind finer, or nudge the dose up. Aim for a 1.8–2.2 g/s flow.',
    color: AppColors.warn,
    icon: Icons.fast_forward_rounded,
  ),
  slow(
    label: 'Slow',
    headline: 'Ran a little slow',
    advice: 'Grind coarser, or lower the dose. Keep the same yield target.',
    color: AppColors.amberSoft,
    icon: Icons.slow_motion_video_rounded,
  ),
  under(
    label: 'Under',
    headline: 'Under-extracted',
    advice: 'Push the yield a little higher or grind finer to unlock more sweetness.',
    color: AppColors.cool,
    icon: Icons.water_drop_outlined,
  ),
  over(
    label: 'Over',
    headline: 'Over-extracted',
    advice: 'Pull a shorter yield or grind coarser to keep bitterness in check.',
    color: AppColors.bad,
    icon: Icons.local_fire_department_rounded,
  );

  const ShotDiagnosis({
    required this.label,
    required this.headline,
    required this.advice,
    required this.color,
    required this.icon,
  });

  final String label;
  final String headline;
  final String advice;
  final Color color;
  final IconData icon;
}

class FlowSample {
  const FlowSample({required this.t, required this.weight, required this.flow});

  final double t;
  final double weight;
  final double flow;

  Map<String, dynamic> toJson() => {
        't': _r(t, 1),
        'w': _r(weight, 1),
        'f': _r(flow, 2),
      };

  factory FlowSample.fromJson(dynamic json) {
    if (json is Map) {
      return FlowSample(
        t: _d(json['t']),
        weight: _d(json['w']),
        flow: _d(json['f']),
      );
    }
    if (json is List) {
      return FlowSample(
        t: _d(json.isNotEmpty ? json[0] : 0),
        weight: _d(json.length > 1 ? json[1] : 0),
        flow: _d(json.length > 2 ? json[2] : 0),
      );
    }
    return const FlowSample(t: 0, weight: 0, flow: 0);
  }

  static double _r(double v, int digits) {
    if (!v.isFinite) return 0;
    final p = math.pow(10, digits);
    return (v * p).roundToDouble() / p;
  }

  static double _d(dynamic v) {
    final parsed = v is num ? v.toDouble() : double.tryParse('$v');
    if (parsed == null || !parsed.isFinite) return 0;
    return parsed;
  }

  static int? _intOrNull(dynamic v) {
    if (v is num) return v.isFinite ? v.toInt() : null;
    if (v == null) return null;
    return int.tryParse(v.toString());
  }
}

class Shot {
  const Shot({
    required this.id,
    required this.date,
    required this.dose,
    required this.yieldGrams,
    required this.duration,
    required this.ratio,
    required this.avgFlow,
    required this.peakFlow,
    required this.firstDrop,
    required this.preinfusion,
    required this.diagnosis,
    this.preInfusionSeconds = 0,
    this.firstDripWeight,
    this.countdownSeconds,
    this.scaleName,
    this.scaleId,
    this.startedAt,
    this.firstDripAt,
    this.completedAt,
    this.target = 0,
    this.cremaScore = 0,
    this.cremaColor = -1,
    this.tastes = const [],
    this.note = '',
    this.curve = const [],
    this.timeSeries = const [],
    this.demo = false,
    this.favorite = false,
  });

  final String id;
  final DateTime date;
  final double dose;
  final double yieldGrams;
  final double duration;
  final double ratio;
  final double avgFlow;
  final double peakFlow;
  final double firstDrop;
  final double preinfusion;
  final ShotDiagnosis diagnosis;

  /// Seconds from pre-infusion start (T0) until the first drip was confirmed
  /// by the scale (T1), i.e. `T1 - T0`. Shown separately from [totalDuration].
  final double preInfusionSeconds;

  /// Coffee weight above baseline (grams) at the instant first drip was
  /// confirmed by the scale. Null for legacy shots or shots without first drip.
  final double? firstDripWeight;

  /// Configured start countdown duration (seconds) used for this shot.
  final int? countdownSeconds;

  /// Connected Bluetooth scale name recorded with this shot (if available).
  final String? scaleName;

  /// Paired Bluetooth scale identifier recorded with this shot (if available).
  final String? scaleId;

  /// Wall-clock timestamp T0: pre-infusion timer start (after the countdown).
  final DateTime? startedAt;

  /// Wall-clock timestamp T1: first drip confirmed from the scale.
  final DateTime? firstDripAt;

  /// Wall-clock timestamp T2: shot end. Durations use the monotonic clock;
  /// these timestamps are stored for history and diagnostics.
  final DateTime? completedAt;

  /// Total shot time (`T2 - T1`), matching extraction time. Starts strictly
  /// when first drip is confirmed; pre-infusion (`T1 - T0`) and countdown are
  /// tracked separately and excluded from TOTAL TIME.
  double get totalDuration => duration;

  final double target;
  final int cremaScore;
  final int cremaColor;
  final List<String> tastes;
  final String note;
  final List<FlowSample> curve;

  /// Timestamped samples with weight, derived flow, optional real pressure,
  /// extraction state and data source. Empty for shots saved before v9; use
  /// [effectiveSeries] to read both formats uniformly.
  final List<TimeSeriesSample> timeSeries;

  final bool demo;

  /// User's own favorite mark, chosen in Shot Comparison (or preserved from
  /// earlier versions). Purely a tasting preference; never derived from data.
  final bool favorite;

  bool get hasTimeSeries => timeSeries.isNotEmpty;

  /// Time-series for profiling and graphs. Legacy shots without a stored
  /// series are mapped from their recorded curve samples with timestamps
  /// anchored to the shot date; no weight or pressure values are invented.
  List<TimeSeriesSample> get effectiveSeries {
    if (timeSeries.isNotEmpty) return timeSeries;
    if (curve.isEmpty) return const [];
    final source = demo ? DataSource.demoScale : DataSource.bleScale;
    return [
      for (final sample in curve)
        TimeSeriesSample(
          timestamp: date.add(
            Duration(milliseconds: (sample.t * 1000).round()),
          ),
          elapsed: sample.t,
          weight: sample.weight,
          flowRate: sample.flow,
          pressure: null,
          state: ExtractionState.idle,
          source: source,
        ),
    ];
  }

  Shot copyWith({
    int? cremaScore,
    int? cremaColor,
    List<String>? tastes,
    String? note,
    bool? favorite,
  }) {
    return Shot(
      id: id,
      date: date,
      dose: dose,
      yieldGrams: yieldGrams,
      duration: duration,
      ratio: ratio,
      avgFlow: avgFlow,
      peakFlow: peakFlow,
      firstDrop: firstDrop,
      preinfusion: preinfusion,
      diagnosis: diagnosis,
      preInfusionSeconds: preInfusionSeconds,
      firstDripWeight: firstDripWeight,
      countdownSeconds: countdownSeconds,
      scaleName: scaleName,
      scaleId: scaleId,
      startedAt: startedAt,
      firstDripAt: firstDripAt,
      completedAt: completedAt,
      target: target,
      cremaScore: cremaScore ?? this.cremaScore,
      cremaColor: cremaColor ?? this.cremaColor,
      tastes: tastes ?? this.tastes,
      note: note ?? this.note,
      curve: curve,
      timeSeries: timeSeries,
      demo: demo,
      favorite: favorite ?? this.favorite,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'dose': dose,
        'yield': yieldGrams,
        'duration': duration,
        'ratio': ratio,
        'avgFlow': avgFlow,
        'peakFlow': peakFlow,
        'firstDrop': firstDrop,
        'preinfusion': preinfusion,
        'preInfusionSeconds': preInfusionSeconds,
        if (firstDripWeight != null) 'firstDripWeight': firstDripWeight,
        if (countdownSeconds != null) 'countdownSeconds': countdownSeconds,
        if (scaleName != null) 'scaleName': scaleName,
        if (scaleId != null) 'scaleId': scaleId,
        if (startedAt != null) 'startedAt': startedAt!.toIso8601String(),
        if (firstDripAt != null) 'firstDripAt': firstDripAt!.toIso8601String(),
        if (completedAt != null) 'completedAt': completedAt!.toIso8601String(),
        'diagnosis': diagnosis.name,
        'target': target,
        'cremaScore': cremaScore,
        'cremaColor': cremaColor,
        'tastes': tastes,
        'note': note,
        'curve': curve.map((s) => s.toJson()).toList(),
        if (timeSeries.isNotEmpty)
          'timeSeries': timeSeries.map((s) => s.toJson()).toList(),
        'demo': demo,
        if (favorite) 'favorite': true,
      };

  factory Shot.fromJson(Map<String, dynamic> json) {
    return Shot(
      id: json['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      dose: FlowSample._d(json['dose']),
      yieldGrams: FlowSample._d(json['yield']),
      duration: FlowSample._d(json['duration']),
      ratio: FlowSample._d(json['ratio']),
      avgFlow: FlowSample._d(json['avgFlow']),
      peakFlow: FlowSample._d(json['peakFlow']),
      firstDrop: FlowSample._d(json['firstDrop']),
      preinfusion: FlowSample._d(json['preinfusion']),
      diagnosis: ShotDiagnosis.values.firstWhere(
        (d) => d.name == json['diagnosis'],
        orElse: () => ShotDiagnosis.balanced,
      ),
      preInfusionSeconds: FlowSample._d(json['preInfusionSeconds']),
      firstDripWeight: json['firstDripWeight'] == null
          ? null
          : FlowSample._d(json['firstDripWeight']),
      countdownSeconds: FlowSample._intOrNull(json['countdownSeconds']),
      scaleName: json['scaleName']?.toString(),
      scaleId: json['scaleId']?.toString(),
      startedAt: _parseDate(json['startedAt']),
      firstDripAt: _parseDate(json['firstDripAt']),
      completedAt: _parseDate(json['completedAt']),
      target: FlowSample._d(json['target']),
      cremaScore: FlowSample._intOrNull(json['cremaScore']) ?? 0,
      cremaColor: FlowSample._intOrNull(json['cremaColor']) ?? -1,
      tastes: (json['tastes'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      note: json['note']?.toString() ?? '',
      curve: _parseCurve(json['curve']),
      timeSeries: _parseTimeSeries(json['timeSeries']),
      demo: json['demo'] == true,
      favorite: json['favorite'] == true,
    );
  }

  static DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    return DateTime.tryParse(raw.toString());
  }

  static List<FlowSample> _parseCurve(dynamic raw) {
    if (raw is! List) return const [];
    final out = <FlowSample>[];
    for (final entry in raw) {
      if (entry is Map || entry is List) {
        out.add(FlowSample.fromJson(entry));
      }
    }
    return out;
  }

  static List<TimeSeriesSample> _parseTimeSeries(dynamic raw) {
    if (raw is! List) return const [];
    final out = <TimeSeriesSample>[];
    for (final entry in raw) {
      if (entry is Map) {
        try {
          out.add(
            TimeSeriesSample.fromJson(Map<String, dynamic>.from(entry)),
          );
        } catch (_) {
          // Ignore a malformed sample rather than losing the whole shot.
        }
      }
    }
    return out;
  }

  static ShotDiagnosis classify({
    required double dose,
    required double yieldGrams,
    required double duration,
    required double avgFlow,
  }) {
    final ratio = dose <= 0 ? 0.0 : yieldGrams / dose;
    if (ratio > 2.75) return ShotDiagnosis.over;
    if (ratio > 0 && ratio < 1.35 && yieldGrams < dose * 1.5) {
      return ShotDiagnosis.under;
    }
    if (duration < 21 || avgFlow > 2.8) return ShotDiagnosis.fast;
    if (duration > 36 || (avgFlow > 0 && avgFlow < 1.05)) return ShotDiagnosis.slow;
    return ShotDiagnosis.balanced;
  }

  /// Downsample a live curve so saved shots stay small.
  static List<FlowSample> simplifyCurve(List<FlowSample> input, {int maxPoints = 90}) {
    if (input.length <= maxPoints) return List.unmodifiable(input);
    final step = input.length / maxPoints;
    final out = <FlowSample>[];
    for (var i = 0; i < maxPoints; i++) {
      out.add(input[(i * step).floor().clamp(0, input.length - 1)]);
    }
    if (out.last.t < input.last.t) out.add(input.last);
    return out;
  }
}

/// Crema swatch palette, light to dark.
const cremaSwatches = <Color>[
  Color(0xFFEBCDA2),
  Color(0xFFD9A566),
  Color(0xFFB97A42),
  Color(0xFF8C552F),
  Color(0xFF5A3620),
];

const cremaNames = <String>['Blonde', 'Golden', 'Caramel', 'Chestnut', 'Dark'];

const tasteOptions = <String>['Sour', 'Sweet', 'Bitter', 'Balanced', 'Chocolate', 'Fruity'];
