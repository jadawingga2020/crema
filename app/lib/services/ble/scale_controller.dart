import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/scale_reading.dart';
import 'icomon_parser.dart';

enum ScaleStatus { disconnected, connecting, connected, demo }

class ScaleController extends ChangeNotifier {
  ScaleController({Stopwatch? demoWatch, SharedPreferences? prefs})
      : _demoWatch = demoWatch ?? Stopwatch() {
    _prefs = prefs;
    _boundId = _prefs?.getString(_kBoundId);
    _boundName = _prefs?.getString(_kBoundName);
  }

  static const _kBoundId = 'crema.boundScaleId';
  static const _kBoundName = 'crema.boundScaleName';

  SharedPreferences? _prefs;
  String? _boundId;
  String? _boundName;

  /// The scale this install is paired with. Once a scale has connected, Crema
  /// only lists, auto-connects to and accepts that device.
  String? get boundDeviceId => _boundId;
  String? get boundDeviceName => _boundName;
  bool get hasBoundScale => _boundId != null && _boundId!.isNotEmpty;

  final StreamController<ScaleReading> _readings =
      StreamController<ScaleReading>.broadcast();

  Stream<ScaleReading> get readings => _readings.stream;

  ScaleStatus _status = ScaleStatus.disconnected;
  String? _deviceName;
  String? _error;
  double _raw = 0;
  double _offset = 0;
  bool _stable = true;
  String? _lastFrameHex;
  int _lastUnit = 0;
  DateTime? _lastReadingAt;
  bool _scanning = false;
  bool _showAll = false;
  bool _autoTried = false;
  List<ScanResult> _results = const [];

  BluetoothDevice? _device;
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _valueSub;
  StreamSubscription<bool>? _isScanningSub;
  Timer? _demoTimer;
  final Stopwatch _demoWatch;
  double _demoWeight = 0;
  double _demoTarget = 0;
  bool _demoShotActive = false;

  ScaleStatus get status => _status;
  bool get isDemo => _status == ScaleStatus.demo;
  bool get isConnected => _status == ScaleStatus.connected;
  bool get isBusy =>
      _status == ScaleStatus.connecting || _scanning;
  String? get deviceName => _deviceName;
  String? get error => _error;
  String? get lastFrameHex => _lastFrameHex;
  int get lastUnit => _lastUnit;
  DateTime? get lastReadingAt => _lastReadingAt;
  bool get scanning => _scanning;
  bool get showAll => _showAll;
  double get rawGrams => _raw;
  double get grams => _raw - _offset;
  bool get stable => _stable;
  List<ScanResult> get results => _results;

  void init() {
    _isScanningSub ??= FlutterBluePlus.isScanning.listen((scanning) {
      if (_scanning != scanning) {
        _scanning = scanning;
        notifyListeners();
      }
    });
  }

  void setShowAll(bool value) {
    if (_showAll == value) return;
    _showAll = value;
    notifyListeners();
  }

  static const Duration _adapterStateTimeout = Duration(seconds: 6);

  /// Returns the current Bluetooth adapter state, waiting briefly for the
  /// platform to finish initializing.
  ///
  /// flutter_blue_plus starts as [BluetoothAdapterState.unknown] on iOS until
  /// its first adapter-state event arrives. Checking only
  /// [FlutterBluePlus.adapterStateNow] therefore reports "Bluetooth is off"
  /// even when Bluetooth is enabled. Subscribing to the state stream asks the
  /// plugin for the real state and waits for the first settled value.
  @visibleForTesting
  static Future<BluetoothAdapterState> resolveAdapterState({
    required BluetoothAdapterState Function() readNow,
    required Stream<BluetoothAdapterState> states,
    Duration timeout = _adapterStateTimeout,
  }) async {
    final current = readNow();
    if (_isSettledAdapterState(current)) return current;
    try {
      return await states.firstWhere(_isSettledAdapterState).timeout(timeout);
    } on TimeoutException {
      return readNow();
    }
  }

  static bool _isSettledAdapterState(BluetoothAdapterState state) =>
      state == BluetoothAdapterState.on ||
      state == BluetoothAdapterState.off ||
      state == BluetoothAdapterState.unauthorized ||
      state == BluetoothAdapterState.unavailable;

  /// User-facing error for an adapter state, or null when Bluetooth is on.
  @visibleForTesting
  static String? adapterErrorFor(BluetoothAdapterState state) {
    switch (state) {
      case BluetoothAdapterState.on:
        return null;
      case BluetoothAdapterState.off:
        return 'Bluetooth is off. Turn it on and try again.';
      case BluetoothAdapterState.unauthorized:
        return 'Bluetooth permission is required to find the scale.';
      case BluetoothAdapterState.unavailable:
        return 'Bluetooth is not available on this device.';
      case BluetoothAdapterState.unknown:
      case BluetoothAdapterState.turningOn:
      case BluetoothAdapterState.turningOff:
        return 'Bluetooth is still starting up. Please try again.';
    }
  }

  static const _platformChannel =
      MethodChannel('com.thanawutwongkongkeaw.crema/updater');

  Future<int?> _androidSdkInt() async {
    try {
      return await _platformChannel.invokeMethod<int>('getSdkInt');
    } catch (_) {
      return null;
    }
  }

  Future<bool> _ensurePermissions() async {
    if (kIsWeb) return true;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final sdkInt = await _androidSdkInt();
      if (sdkInt != null && sdkInt >= 31) {
        final statuses = await [
          Permission.bluetoothScan,
          Permission.bluetoothConnect,
        ].request();
        final scan = statuses[Permission.bluetoothScan]?.isGranted ?? false;
        final connect =
            statuses[Permission.bluetoothConnect]?.isGranted ?? false;
        if (scan && connect) return true;
      } else if (sdkInt != null && sdkInt <= 30) {
        final location = await Permission.locationWhenInUse.request();
        if (location.isGranted) return true;
      } else {
        // Fallback when platform channel is unavailable (e.g. unit tests):
        // require both Nearby Devices permissions and, if location is not
        // permanently denied on legacy devices, verify it as well.
        final statuses = await [
          Permission.bluetoothScan,
          Permission.bluetoothConnect,
          Permission.locationWhenInUse,
        ].request();
        final scan = statuses[Permission.bluetoothScan]?.isGranted ?? false;
        final connect =
            statuses[Permission.bluetoothConnect]?.isGranted ?? false;
        final location =
            statuses[Permission.locationWhenInUse]?.isGranted ?? false;
        if (scan && connect && location) return true;
      }
      _error = 'Bluetooth permission is required to find the scale.';
      notifyListeners();
      return false;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final result = await Permission.bluetooth.request();
      if (result.isGranted || result.isLimited) return true;
      _error = 'Bluetooth permission is required to find the scale.';
      notifyListeners();
      return false;
    }
    return true;
  }

  Future<void> scan() async {
    if (_scanning) return;
    _error = null;
    if (!await _ensurePermissions()) return;

    try {
      var adapterState = await resolveAdapterState(
        readNow: () => FlutterBluePlus.adapterStateNow,
        states: FlutterBluePlus.adapterState,
      );

      // Android can ask the user to turn Bluetooth on. iOS cannot; the user
      // controls Bluetooth from Control Center / Settings.
      if (defaultTargetPlatform == TargetPlatform.android &&
          adapterState != BluetoothAdapterState.on &&
          adapterState != BluetoothAdapterState.unauthorized &&
          adapterState != BluetoothAdapterState.unavailable) {
        try {
          await FlutterBluePlus.turnOn(timeout: 25);
          adapterState = await resolveAdapterState(
            readNow: () => FlutterBluePlus.adapterStateNow,
            states: FlutterBluePlus.adapterState,
          );
        } catch (_) {
          // The adapter-state error below explains what went wrong.
        }
      }

      final adapterError = adapterErrorFor(adapterState);
      if (adapterError != null) {
        _error = adapterError;
        notifyListeners();
        return;
      }

      _results = const [];
      _autoTried = false;
      notifyListeners();

      _scanSub ??= FlutterBluePlus.scanResults.listen((results) {
        _results = _mergeResults(results);
        notifyListeners();
      });

      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 12),
        continuousUpdates: true,
        removeIfGone: const Duration(seconds: 4),
      );
      _scanning = true;
      notifyListeners();
    } catch (e) {
      _error = _friendlyError(e);
      _scanning = false;
      notifyListeners();
    }
  }

  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
    _scanning = false;
    notifyListeners();
  }

  List<ScanResult> _mergeResults(List<ScanResult> incoming) {
    final map = <String, ScanResult>{};
    for (final r in _results) {
      map[r.device.remoteId.str] = r;
    }
    for (final r in incoming) {
      final existing = map[r.device.remoteId.str];
      if (existing == null || r.timeStamp.isAfter(existing.timeStamp)) {
        map[r.device.remoteId.str] = r;
      }
    }
    final list = map.values.where(_isVisible).toList();
    list.sort((a, b) {
      final aCompat = _compatible(a);
      final bCompat = _compatible(b);
      if (aCompat != bCompat) return aCompat ? -1 : 1;
      return b.rssi.compareTo(a.rssi);
    });
    if (hasBoundScale &&
        !isConnected &&
        _status != ScaleStatus.connecting &&
        !_autoTried) {
      for (final r in list) {
        if (r.device.remoteId.str == _boundId) {
          _autoTried = true;
          unawaited(connect(r));
          break;
        }
      }
    }
    return list;
  }

  bool _isVisible(ScanResult r) {
    if (hasBoundScale) return r.device.remoteId.str == _boundId;
    final name = _nameOf(r);
    if (_compatible(r)) return true;
    if (_showAll) return name.isNotEmpty || r.advertisementData.serviceUuids.isNotEmpty;
    return name.isNotEmpty;
  }

  static bool _matchesUuid(String raw, String fullUuid, String shortUuid) {
    final normalized = raw.trim().toLowerCase();
    return normalized == shortUuid || normalized == fullUuid;
  }

  bool _compatible(ScanResult r) {
    final name = _nameOf(r).toLowerCase();
    if (name.contains('scale') ||
        name.contains('icomon') ||
        name.contains('nutri') ||
        name.contains('coffee') ||
        name.startsWith('my')) {
      return true;
    }
    return r.advertisementData.serviceUuids.any(
      (u) => _matchesUuid(u.str, IcomonParser.serviceUuid, 'ffb0'),
    );
  }

  String _nameOf(ScanResult r) {
    final adv = r.advertisementData.advName.trim();
    if (adv.isNotEmpty) return adv;
    final platform = r.device.platformName.trim();
    return platform;
  }

  Future<void> connect(ScanResult result) async {
    if (_status == ScaleStatus.connecting) return;
    final deviceId = result.device.remoteId.str;
    if (hasBoundScale && deviceId != _boundId) {
      _error = 'This scale is not paired with Crema. Forget the saved scale first.';
      notifyListeners();
      return;
    }
    await FlutterBluePlus.stopScan();
    _scanning = false;
    _autoTried = true;
    _status = ScaleStatus.connecting;
    _deviceName = _nameOf(result);
    _error = null;
    _notifyListenersSafely();

    await _valueSub?.cancel();
    await _connSub?.cancel();
    _valueSub = null;
    _connSub = null;
    final priorDevice = _device;
    if (priorDevice != null && priorDevice.remoteId.str != deviceId) {
      try {
        await priorDevice.disconnect();
      } catch (_) {}
    }

    try {
      _device = result.device;
      await result.device.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 16),
        mtu: 185,
      );

      final services = await result.device.discoverServices();
      BluetoothCharacteristic? notify;
      for (final s in services) {
        if (_matchesUuid(s.uuid.str, IcomonParser.serviceUuid, 'ffb0')) {
          for (final c in s.characteristics) {
            if (_matchesUuid(c.uuid.str, IcomonParser.notifyUuid, 'ffb2')) {
              notify = c;
              break;
            }
          }
        }
        if (notify != null) break;
      }
      // Fallback: some firmware exposes FFB2 in another service.
      if (notify == null) {
        for (final s in services) {
          for (final c in s.characteristics) {
            if (_matchesUuid(c.uuid.str, IcomonParser.notifyUuid, 'ffb2')) {
              notify = c;
              break;
            }
          }
          if (notify != null) break;
        }
      }
      if (notify == null) {
        throw StateError('This device does not expose the scale channel (FFB2).');
      }

      await notify.setNotifyValue(true);
      _valueSub?.cancel();
      _valueSub = notify.onValueReceived.listen(_onBytes);

      _connSub?.cancel();
      _connSub = result.device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected &&
            _status == ScaleStatus.connected) {
          _valueSub?.cancel();
          _connSub?.cancel();
          _valueSub = null;
          _connSub = null;
          _device = null;
          _status = ScaleStatus.disconnected;
          _error = 'The scale disconnected.';
          notifyListeners();
        }
      });

      _stopDemo();
      _status = ScaleStatus.connected;
      _stable = true;
      if (!hasBoundScale) {
        _boundId = deviceId;
        _boundName = _deviceName;
        final p = _prefs;
        if (p != null) {
          unawaited(p.setString(_kBoundId, deviceId));
          if (_deviceName != null && _deviceName!.isNotEmpty) {
            unawaited(p.setString(_kBoundName, _deviceName!));
          }
        }
      }
      _notifyListenersSafely();
    } catch (e) {
      _error = _friendlyError(e);
      _status = ScaleStatus.disconnected;
      try {
        await _device?.disconnect();
      } catch (_) {}
      notifyListeners();
    }
  }

  void _onBytes(List<int> bytes) {
    _lastFrameHex = IcomonParser.hex(bytes);
    final reading = IcomonParser.parse(bytes);
    if (reading == null) {
      _lastReadingAt = DateTime.now();
      notifyListeners();
      return;
    }
    _lastUnit = reading.unit;
    if (!reading.unitChanged) {
      _raw = reading.grams;
      _stable = reading.stable;
    }
    _lastReadingAt = DateTime.now();
    _emit();
  }

  void _emit() {
    final reading = ScaleReading(
      grams: grams,
      stable: _stable,
      timestamp: _lastReadingAt ?? DateTime.now(),
      unit: _lastUnit,
      frame: isDemo ? 'demo' : 'live',
    );
    if (!_readings.isClosed) _readings.add(reading);
    notifyListeners();
  }

  void tare() {
    _offset = _raw;
    _stable = true;
    _emit();
  }

  void resetTare() {
    _offset = 0;
    _emit();
  }

  void enableDemo() {
    _stopDemo();
    _status = ScaleStatus.demo;
    _deviceName = 'Demo scale';
    _error = null;
    _raw = 0;
    _offset = 0;
    _stable = true;
    _lastFrameHex = null;
    _emit();
  }

  void exitDemo() {
    if (_status != ScaleStatus.demo) return;
    _stopDemo();
    _status = ScaleStatus.disconnected;
    _deviceName = null;
    _raw = 0;
    _offset = 0;
    _stable = true;
    notifyListeners();
  }

  /// Simulates a realistic espresso extraction towards [target] grams.
  ///
  /// This is demo-only data. It is never mixed with readings from a real
  /// scale, and shots created in demo mode stay marked as demo in history.
  void startDemoShot(double target) {
    _stopDemo();
    if (_status != ScaleStatus.demo) enableDemo();
    _demoShotActive = true;
    _demoTarget = target;
    _demoWeight = 0;
    _demoWatch
      ..reset()
      ..start();
    _raw = 0;
    _offset = 0;
    _emit();
    _startDemoTimer();
  }

  void pauseDemoShot() {
    if (!_demoShotActive) return;
    _cancelDemoTimer();
    _demoWatch.stop();
  }

  void resumeDemoShot() {
    if (!_demoShotActive || _demoWatch.isRunning) return;
    _demoWatch.start();
    _startDemoTimer();
  }

  void stopDemoShot() {
    _stopDemo();
    _raw = _raw.clamp(0, double.infinity);
    _stable = true;
    if (_status == ScaleStatus.demo) _emit();
  }

  void _startDemoTimer() {
    _cancelDemoTimer();
    final rnd = math.Random();
    _demoTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!_demoShotActive) return;
      final t = _demoWatch.elapsedMilliseconds / 1000.0;
      // Simulated profile (demo data only): a slow ramp that lets the
      // pre-infusion and build-up phases be measured from weight, a steady
      // main extraction, then a gentle decline that reaches the 36 g target
      // during the declining-flow phase so every phase is visible.
      double flow;
      if (t < 0.2) {
        flow = 0;
      } else if (t < 5.0) {
        flow = 2.28 * (t - 0.2) / 4.8;
      } else if (t < 14.0) {
        flow = 2.28 + math.sin(t * 2.1) * 0.07;
      } else if (t < 19.8) {
        final p = (t - 14.0) / 5.8;
        flow = 2.28 - 1.28 * p + math.sin(t * 2.1) * 0.05;
      } else {
        flow = 1.0 - 0.06 * (t - 19.8) + math.sin(t * 2.1) * 0.04;
      }
      if (t >= 0.2) flow += rnd.nextDouble() * 0.04;
      _demoWeight += flow * 0.1;
      if (_demoWeight >= _demoTarget) {
        _demoWeight = _demoTarget;
        _raw = _demoWeight;
        _stable = true;
        _lastReadingAt = DateTime.now();
        _emit();
        _demoShotActive = false;
        _demoWatch.stop();
        _cancelDemoTimer();
        return;
      }
      _raw = _demoWeight + (rnd.nextDouble() - 0.5) * 0.08;
      _stable = false;
      _lastReadingAt = DateTime.now();
      _emit();
    });
  }

  void _stopDemo() {
    _cancelDemoTimer();
    _demoShotActive = false;
    _demoWatch
      ..stop()
      ..reset();
    _demoWeight = 0;
  }

  void _cancelDemoTimer() {
    _demoTimer?.cancel();
    _demoTimer = null;
  }

  Future<void> disconnect() async {
    _stopDemo();
    await _valueSub?.cancel();
    await _connSub?.cancel();
    _valueSub = null;
    _connSub = null;
    try {
      await _device?.disconnect();
    } catch (_) {}
    _device = null;
    _status = ScaleStatus.disconnected;
    _deviceName = null;
    _raw = 0;
    _offset = 0;
    _stable = true;
    _autoTried = false;
    notifyListeners();
  }

  /// Starts a scan for the paired scale as soon as the app opens. Only the
  /// bound device is listed and auto-connected, so other BLE devices are
  /// ignored.
  Future<void> autoConnectBound() async {
    if (!hasBoundScale || isConnected || _status == ScaleStatus.connecting) {
      return;
    }
    await scan();
  }

  /// Removes the paired-scale lock so another ICOMON scale can be paired.
  Future<void> forgetBoundScale({bool disconnect = true}) async {
    _boundId = null;
    _boundName = null;
    _autoTried = false;
    final p = _prefs;
    if (p != null) {
      await p.remove(_kBoundId);
      await p.remove(_kBoundName);
    }
    if (disconnect && _status != ScaleStatus.disconnected) {
      await this.disconnect();
    } else {
      notifyListeners();
    }
  }

  String _friendlyError(Object e) {
    final text = e.toString();
    if (text.contains('permission')) return 'Bluetooth permission was denied.';
    if (text.contains('turnOn')) return 'Bluetooth is off. Turn it on and try again.';
    if (text.contains('timeout') || text.contains('Timed out')) {
      return 'The scale did not respond. Move closer and try again.';
    }
    return text.replaceFirst('Exception: ', '').replaceFirst('StateError: ', '');
  }

  void _notifyListenersSafely() => notifyListeners();

  @override
  void dispose() {
    _stopDemo();
    _scanSub?.cancel();
    _valueSub?.cancel();
    _connSub?.cancel();
    _isScanningSub?.cancel();
    _readings.close();
    super.dispose();
  }
}
