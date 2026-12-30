import 'dart:math' as math;

import '../../models/scale_reading.dart';

/// Parser for the two notification frame shapes used by ICOMON kitchen
/// and coffee scales. See docs/icomon-protocol-notes.md.
abstract class IcomonParser {
  static const serviceUuid = '0000ffb0-0000-1000-8000-00805f9b34fb';
  static const notifyUuid = '0000ffb2-0000-1000-8000-00805f9b34fb';
  static const writeUuid = '0000ffb1-0000-1000-8000-00805f9b34fb';

  static ScaleReading? parse(List<int> data, {DateTime? now}) {
    final stamp = now ?? DateTime.now();
    if (data.length >= 8 && data.length <= 14) {
      return _parseKitchen(data, stamp);
    }
    if (data.length > 14) return _parseCoffee(data, stamp);
    return null;
  }

  /// 8-byte kitchen frame:
  ///   AC | type | flag | w2 w1 w0 | unit | checksum
  /// type: 0xCA stable, 0xCE live, 0xCC unit
  static ScaleReading? _parseKitchen(List<int> data, DateTime stamp) {
    if (data[0] != 0xAC) return null;
    final type = data[1];
    if (type != 0xCA && type != 0xCE && type != 0xCC) return null;
    final sum = (data[2] + data[3] + data[4] + data[5] + data[6]) & 0xFF;
    if (sum != data[7]) return null;

    final flag = data[2];
    final negative = flag & 0x01 != 0;
    final precision = (flag >> 1) & 0x07;
    final magnitude = (data[3] << 16) | (data[4] << 8) | data[5];
    final unit = data[6];
    final value = magnitude / math.pow(10, precision).toDouble();
    final grams = _toGrams(negative ? -value : value, unit);
    if (grams == null || !grams.isFinite) return null;

    return ScaleReading(
      grams: grams,
      stable: type == 0xCA,
      unitChanged: type == 0xCC,
      unit: unit,
      timestamp: stamp,
      frame: 'kitchen',
      raw: List<int>.unmodifiable(data),
    );
  }

  /// Long coffee-scale frame:
  ///   [2] status (high nibble sign, low nibble == 1 -> stable)
  ///   [3..6] 28-bit magnitude, grams = magnitude / 1000
  static ScaleReading? _parseCoffee(List<int> data, DateTime stamp) {
    final status = data[2];
    final stable = (status & 0x0F) == 0x01;
    final signNibble = status >> 4;
    final negative = signNibble == 0x8 || signNibble == 0xC;
    final magnitude =
        ((data[3] & 0x0F) << 24) | (data[4] << 16) | (data[5] << 8) | data[6];
    final grams = magnitude / 1000.0;

    return ScaleReading(
      grams: negative ? -grams : grams,
      stable: stable,
      timestamp: stamp,
      frame: 'coffee',
      raw: List<int>.unmodifiable(data),
    );
  }

  static double? _toGrams(double value, int unit) {
    switch (unit) {
      case 0: // g
        return value;
      case 1: // ml water
      case 5: // ml milk (approximate)
        return value;
      case 2: // lb
        return value * 453.59237;
      case 3: // oz
        return value * 28.349523;
      case 4: // mg
        return value / 1000.0;
      case 6: // fl oz water
      case 7: // fl oz milk
        return value * 29.57353;
      default:
        return null;
    }
  }

  static String hex(List<int> data) =>
      data.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');

  static String describeUnit(int unit) {
    switch (unit) {
      case 0:
        return 'g';
      case 1:
        return 'ml';
      case 2:
        return 'lb';
      case 3:
        return 'oz';
      case 4:
        return 'mg';
      case 5:
        return 'ml milk';
      case 6:
        return 'fl oz';
      case 7:
        return 'fl oz milk';
      default:
        return 'unit $unit';
    }
  }
}
