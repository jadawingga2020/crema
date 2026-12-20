/// A decoded weight notification from an ICOMON-protocol scale.
class ScaleReading {
  const ScaleReading({
    required this.grams,
    required this.stable,
    required this.timestamp,
    this.unitChanged = false,
    this.unit = 0,
    this.frame = '',
    this.raw = const [],
  });

  final double grams;
  final bool stable;
  final DateTime timestamp;
  final bool unitChanged;
  final int unit;
  final String frame;
  final List<int> raw;
}
