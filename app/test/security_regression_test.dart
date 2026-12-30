import 'dart:convert';

import 'package:crema/models/shot.dart';
import 'package:crema/services/shot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ShotRepository preserves valid shots when one entry is corrupted',
      () async {
    final validShot = Shot(
      id: 'valid-1',
      date: DateTime(2026, 12, 30, 8, 0),
      dose: 20.5,
      yieldGrams: 37.0,
      duration: 28.0,
      ratio: 37.0 / 20.5,
      avgFlow: 37.0 / 28.0,
      peakFlow: 2.0,
      firstDrop: 4.0,
      preinfusion: 4.0,
      diagnosis: ShotDiagnosis.balanced,
      target: 37.0,
    ).toJson();

    final corruptShot = <String, dynamic>{
      'id': 'corrupt-1',
      'cremaScore': 'not-a-number',
      'curve': ['bad-item', [1.0, 2.0, 0.5]],
    };

    SharedPreferences.setMockInitialValues({
      'crema.shots.v1': jsonEncode([validShot, 'not-a-map', corruptShot]),
      'crema.comparison.note.valid-1__other': 'Keep me until deleted',
      'crema.comparison.note.other-a__other-b': 'Unrelated note',
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = ShotRepository(prefs);
    await repo.load();

    // Never wipes persisted history with demo seed data.
    expect(repo.shots.any((s) => s.id == 'valid-1'), isTrue);
    expect(repo.shots.every((s) => !s.id.startsWith('seed-')), isTrue);

    // Deleting a shot removes only its comparison notes.
    await repo.delete('valid-1');
    expect(prefs.getString('crema.comparison.note.valid-1__other'), isNull);
    expect(
      prefs.getString('crema.comparison.note.other-a__other-b'),
      'Unrelated note',
    );

    // Clearing history removes remaining comparison notes.
    await repo.clear();
    expect(prefs.getString('crema.comparison.note.other-a__other-b'), isNull);
  });

  test('ShotRepository never overwrites undecodable history with seed data',
      () async {
    SharedPreferences.setMockInitialValues({
      'crema.shots.v1': '{broken-json',
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = ShotRepository(prefs);
    await repo.load();

    expect(repo.shots, isEmpty);
    expect(prefs.getString('crema.shots.v1'), '{broken-json');
  });

  test('FlowSample.fromJson sanitizes non-finite and invalid values', () {
    final sample = FlowSample.fromJson({'t': 'NaN', 'w': 'Infinity', 'f': -0.0});
    expect(sample.t, 0);
    expect(sample.weight, 0);
    expect(sample.flow.isFinite, isTrue);
    final invalid = FlowSample.fromJson('unexpected');
    expect(invalid.t, 0);
    expect(invalid.weight, 0);
    expect(invalid.flow, 0);
  });
}
