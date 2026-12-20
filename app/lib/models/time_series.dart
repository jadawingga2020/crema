/// Where a time-series sample came from.
///
/// Real scale readings and simulated demo readings are kept apart at sample
/// level so a saved shot can never be mistaken for measured data.
enum DataSource { bleScale, demoScale }

extension DataSourceInfo on DataSource {
  bool get isSimulated => this == DataSource.demoScale;

  String get storageName => name;

  static DataSource fromStorage(Object? value) {
    for (final source in DataSource.values) {
      if (source.name == value) return source;
    }
    return DataSource.bleScale;
  }
}

/// Extraction phases tracked by the profiler. [idle] is used outside a shot
/// and for legacy samples whose phase was never recorded.
enum ExtractionState {
  idle,
  preInfusion,
  pressureBuildUp,
  mainExtraction,
  decliningFlow,
  complete,
}

extension ExtractionStateInfo on ExtractionState {
  bool get isPhase => this != ExtractionState.idle;

  bool get isProfilingPhase =>
      this != ExtractionState.idle && this != ExtractionState.complete;

  static ExtractionState fromStorage(Object? value) {
    for (final state in ExtractionState.values) {
      if (state.name == value) return state;
    }
    return ExtractionState.idle;
  }
}

/// One timestamped sample in a shot's time-series.
///
/// [pressure] is nullable on purpose: Crema does not invent pressure values
/// when no pressure sensor is connected. [elapsed] is the shot clock in
/// seconds, while [timestamp] is the wall-clock instant the reading was taken.
class TimeSeriesSample {
  const TimeSeriesSample({
    required this.timestamp,
    required this.elapsed,
    required this.weight,
    this.flowRate,
    this.pressure,
    this.state = ExtractionState.idle,
    required this.source,
  });

  final DateTime timestamp;
  final double elapsed;
  final double weight;

  /// Flow rate in g/s, calculated from weight over the selected window.
  final double? flowRate;

  /// Pressure in bar from a real pressure source. Null means not measured.
  final double? pressure;

  /// Extraction phase assigned when this sample was recorded.
  final ExtractionState state;

  /// Real BLE scale or simulated demo scale.
  final DataSource source;

  TimeSeriesSample copyWith({
    DateTime? timestamp,
    double? elapsed,
    double? weight,
    double? flowRate,
    double? pressure,
    bool clearPressure = false,
    ExtractionState? state,
    DataSource? source,
  }) {
    return TimeSeriesSample(
      timestamp: timestamp ?? this.timestamp,
      elapsed: elapsed ?? this.elapsed,
      weight: weight ?? this.weight,
      flowRate: flowRate ?? this.flowRate,
      pressure: clearPressure ? null : pressure ?? this.pressure,
      state: state ?? this.state,
      source: source ?? this.source,
    );
  }

  Map<String, dynamic> toJson() => {
        'ts': timestamp.toIso8601String(),
        't': _r(elapsed, 3),
        'w': _r(weight, 2),
        if (flowRate != null) 'f': _r(flowRate!, 2),
        if (pressure != null) 'p': _r(pressure!, 2),
        'state': state.name,
        'source': source.name,
      };

  factory TimeSeriesSample.fromJson(Map<String, dynamic> json) {
    final elapsed = _d(json['t']) ?? 0;
    final timestamp = DateTime.tryParse(json['ts']?.toString() ?? '');
    return TimeSeriesSample(
      timestamp: timestamp ??
          DateTime.fromMillisecondsSinceEpoch((elapsed * 1000).round()),
      elapsed: elapsed,
      weight: _d(json['w']) ?? 0,
      flowRate: _d(json['f']),
      pressure: _d(json['p']),
      state: ExtractionStateInfo.fromStorage(json['state']),
      source: DataSourceInfo.fromStorage(json['source']),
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
    if (value == null) return null;
    if (value is num) {
      final d = value.toDouble();
      return d.isFinite ? d : null;
    }
    final parsed = double.tryParse('$value');
    return parsed != null && parsed.isFinite ? parsed : null;
  }
}

/// Downsample a time-series for storage while keeping its first and last
/// samples, their real timestamps, phase states and data source.
List<TimeSeriesSample> simplifyTimeSeries(
  List<TimeSeriesSample> input, {
  int maxPoints = 240,
}) {
  if (input.isEmpty) return const [];
  if (input.length <= maxPoints) return List.unmodifiable(input);
  final step = (input.length - 1) / (maxPoints - 1);
  final out = <TimeSeriesSample>[];
  var lastIndex = -1;
  for (var i = 0; i < maxPoints; i++) {
    final index = (i * step).round().clamp(0, input.length - 1);
    if (index == lastIndex) continue;
    lastIndex = index;
    out.add(input[index]);
  }
  if (!identical(out.last, input.last)) out.add(input.last);
  return List.unmodifiable(out);
}
