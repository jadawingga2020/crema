import 'package:crema/services/ble/icomon_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('IcomonParser kitchen frames', () {
    test('parses a stable 123.4 g frame', () {
      final reading = IcomonParser.parse(
        [0xAC, 0xCA, 0x02, 0x00, 0x04, 0xD2, 0x00, 0xD8],
      );
      expect(reading, isNotNull);
      expect(reading!.grams, closeTo(123.4, 0.001));
      expect(reading.stable, isTrue);
      expect(reading.unit, 0);
      expect(reading.unitChanged, isFalse);
      expect(reading.frame, 'kitchen');
    });

    test('parses live frames and negative weight', () {
      // -12.3 g live: magnitude 123, precision 1, sign bit set.
      final reading = IcomonParser.parse(
        [0xAC, 0xCE, 0x03, 0x00, 0x00, 0x7B, 0x00, 0x7E],
      );
      expect(reading, isNotNull);
      expect(reading!.grams, closeTo(-12.3, 0.001));
      expect(reading.stable, isFalse);
    });

    test('flags unit-change frames', () {
      final reading = IcomonParser.parse(
        [0xAC, 0xCC, 0x00, 0x00, 0x00, 0x00, 0x03, 0x03],
      );
      expect(reading, isNotNull);
      expect(reading!.unitChanged, isTrue);
      expect(reading.unit, 3);
    });

    test('rejects frames with a bad checksum', () {
      expect(
        IcomonParser.parse(
          [0xAC, 0xCA, 0x02, 0x00, 0x04, 0xD2, 0x00, 0xD9],
        ),
        isNull,
      );
    });

    test('converts ounces to grams', () {
      // 1.0 oz = 28.349523 g (magnitude 10, precision 1, unit 3).
      final reading = IcomonParser.parse(
        [0xAC, 0xCA, 0x02, 0x00, 0x00, 0x0A, 0x03, 0x0F],
      );
      expect(reading, isNotNull);
      expect(reading!.grams, closeTo(28.349523, 0.001));
    });

    test('rejects unknown payloads', () {
      expect(IcomonParser.parse([1, 2, 3]), isNull);
      expect(
        IcomonParser.parse(
          [0xAC, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00],
        ),
        isNull,
      );
      // Unknown unit code (0x09) with valid checksum (0x02 + 0x0A + 0x09 = 0x15).
      expect(
        IcomonParser.parse(
          [0xAC, 0xCA, 0x02, 0x00, 0x00, 0x0A, 0x09, 0x15],
        ),
        isNull,
      );
    });
  });

  group('IcomonParser coffee frames', () {
    test('parses a long stable frame in 0.001 g', () {
      final reading = IcomonParser.parse([
        0, 0, 0x01, 0x00, 0x01, 0xE2, 0x40, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0,
      ]);
      expect(reading, isNotNull);
      expect(reading!.grams, closeTo(123.456, 0.001));
      expect(reading.stable, isTrue);
      expect(reading.frame, 'coffee');
    });

    test('reads the sign and stability from the status byte', () {
      final negative = IcomonParser.parse([
        0, 0, 0x82, 0x00, 0x00, 0x00, 0x64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0,
      ]);
      expect(negative, isNotNull);
      expect(negative!.grams, closeTo(-0.1, 0.001));
      expect(negative.stable, isFalse);
    });
  });

  test('hex formats bytes as uppercase pairs', () {
    expect(IcomonParser.hex([0xAC, 0x0A, 0xFF]), 'AC 0A FF');
  });
}
