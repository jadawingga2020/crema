import 'dart:async';

import 'package:crema/models/scale_reading.dart';
import 'package:crema/services/ble/scale_controller.dart';

/// Deterministic stopwatch for phase, shot and demo clocks.
class FakeWatch implements Stopwatch {
  Duration _elapsed = Duration.zero;
  bool _running = false;

  @override
  int get frequency => 1000000;

  @override
  int get elapsedTicks => _elapsed.inMicroseconds;

  @override
  Duration get elapsed => _elapsed;

  @override
  int get elapsedMicroseconds => _elapsed.inMicroseconds;

  @override
  int get elapsedMilliseconds => _elapsed.inMilliseconds;

  @override
  bool get isRunning => _running;

  @override
  void start() => _running = true;

  @override
  void stop() => _running = false;

  @override
  void reset() {
    _elapsed = Duration.zero;
    _running = false;
  }

  void advance(Duration duration) {
    if (_running) _elapsed += duration;
  }
}

/// A connected BLE-style scale we can drive directly and disconnect at will.
class ControllableScale extends ScaleController {
  final StreamController<ScaleReading> _controller =
      StreamController<ScaleReading>.broadcast(sync: true);
  bool _connected = true;
  double _grams = 0;

  @override
  Stream<ScaleReading> get readings => _controller.stream;

  @override
  ScaleStatus get status =>
      _connected ? ScaleStatus.connected : ScaleStatus.disconnected;

  @override
  bool get isConnected => _connected;

  @override
  bool get isDemo => false;

  @override
  double get grams => _grams;

  @override
  bool get stable => true;

  void setConnected(bool value) {
    if (_connected == value) return;
    _connected = value;
    notifyListeners();
  }

  void emit(double grams, {bool stable = false, DateTime? at}) {
    _grams = grams;
    _controller.add(
      ScaleReading(
        grams: grams,
        stable: stable,
        timestamp: at ?? DateTime.now(),
        frame: 'test',
      ),
    );
  }

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }
}
