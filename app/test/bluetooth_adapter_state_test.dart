import 'dart:async';

import 'package:crema/services/ble/scale_controller.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveAdapterState', () {
    test('uses the current state when it is already settled', () async {
      final state = await ScaleController.resolveAdapterState(
        readNow: () => BluetoothAdapterState.on,
        states: const Stream<BluetoothAdapterState>.empty(),
        timeout: const Duration(milliseconds: 50),
      );

      expect(state, BluetoothAdapterState.on);
    });

    test('waits through iOS unknown/turningOn until Bluetooth is on', () async {
      final states = StreamController<BluetoothAdapterState>();
      addTearDown(states.close);

      final future = ScaleController.resolveAdapterState(
        readNow: () => BluetoothAdapterState.unknown,
        states: states.stream,
        timeout: const Duration(seconds: 2),
      );

      states.add(BluetoothAdapterState.unknown);
      states.add(BluetoothAdapterState.turningOn);
      states.add(BluetoothAdapterState.on);

      expect(await future, BluetoothAdapterState.on);
      expect(states.hasListener, isFalse);
    });

    test('reports off as soon as the adapter settles off', () async {
      final states = StreamController<BluetoothAdapterState>();
      addTearDown(states.close);

      final future = ScaleController.resolveAdapterState(
        readNow: () => BluetoothAdapterState.unknown,
        states: states.stream,
        timeout: const Duration(seconds: 2),
      );
      states.add(BluetoothAdapterState.off);

      expect(await future, BluetoothAdapterState.off);
    });

    test(
      'falls back to the current state when the adapter never settles',
      () async {
        final states = StreamController<BluetoothAdapterState>();
        addTearDown(states.close);

        final state = await ScaleController.resolveAdapterState(
          readNow: () => BluetoothAdapterState.unknown,
          states: states.stream,
          timeout: const Duration(milliseconds: 20),
        );

        expect(state, BluetoothAdapterState.unknown);
      },
    );
  });

  group('adapterErrorFor', () {
    test('only on has no error', () {
      expect(ScaleController.adapterErrorFor(BluetoothAdapterState.on), isNull);
      for (final state in BluetoothAdapterState.values) {
        if (state == BluetoothAdapterState.on) continue;
        expect(
          ScaleController.adapterErrorFor(state),
          isNotNull,
          reason: '$state should explain the problem',
        );
      }
    });

    test('explains unknown, unauthorized, unavailable and off distinctly', () {
      expect(
        ScaleController.adapterErrorFor(BluetoothAdapterState.unknown),
        contains('starting up'),
      );
      expect(
        ScaleController.adapterErrorFor(BluetoothAdapterState.turningOn),
        contains('starting up'),
      );
      expect(
        ScaleController.adapterErrorFor(BluetoothAdapterState.unauthorized),
        contains('permission'),
      );
      expect(
        ScaleController.adapterErrorFor(BluetoothAdapterState.unavailable),
        contains('not available'),
      );
      expect(
        ScaleController.adapterErrorFor(BluetoothAdapterState.off),
        contains('off'),
      );
    });
  });
}
