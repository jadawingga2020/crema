/// A pressure measurement from a real pressure sensor, in bar.
class PressureReading {
  const PressureReading({
    required this.bar,
    required this.timestamp,
  });

  final double bar;
  final DateTime timestamp;
}

/// Contract for a future pressure sensor integration (for example a BLE
/// pressure transducer or a machine with a pressure output).
///
/// Crema ships with no implementation of this interface and never simulates
/// pressure. While no connected source exists, pressure samples stay `null`
/// and the UI shows "Not connected".
abstract class PressureDataSource {
  /// Stable identifier for the source, e.g. `ble-pressure`.
  String get id;

  /// Human readable source name.
  String get displayName;

  /// Whether a real sensor is currently connected and streaming.
  bool get isConnected;

  /// Live pressure readings in bar. Only real sensor values are emitted.
  Stream<PressureReading> get readings;

  Future<void> connect();

  Future<void> disconnect();
}
