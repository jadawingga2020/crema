import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/shot.dart';

class ShotRepository extends ChangeNotifier {
  ShotRepository(this._prefs);

  static const _key = 'crema.shots.v1';
  final SharedPreferences _prefs;
  List<Shot> _shots = [];

  List<Shot> get shots => List.unmodifiable(_shots);
  bool get isEmpty => _shots.isEmpty;

  Future<void> load() async {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      _shots = _seed();
      await _persist();
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        _shots = [];
        notifyListeners();
        return;
      }
      final parsed = <Shot>[];
      for (final entry in decoded) {
        if (entry is! Map) continue;
        try {
          parsed.add(Shot.fromJson(Map<String, dynamic>.from(entry)));
        } catch (_) {
          // Skip a single corrupted shot rather than wiping user history.
        }
      }
      parsed.sort((a, b) => b.date.compareTo(a.date));
      _shots = parsed;
    } catch (_) {
      // Never overwrite stored user history with demo seed data on decode error.
      _shots = [];
    }
    notifyListeners();
  }

  Future<void> add(Shot shot) async {
    _shots = [shot, ..._shots];
    await _persist();
    notifyListeners();
  }

  Future<void> update(Shot shot) async {
    _shots = _shots.map((s) => s.id == shot.id ? shot : s).toList();
    await _persist();
    notifyListeners();
  }

  Future<void> delete(String id) async {
    _shots = _shots.where((s) => s.id != id).toList();
    await _persist();
    await _removeComparisonNotesFor(id);
    notifyListeners();
  }

  Future<void> restore(Shot shot) async {
    if (_shots.any((s) => s.id == shot.id)) return;
    _shots = [..._shots, shot]..sort((a, b) => b.date.compareTo(a.date));
    await _persist();
    notifyListeners();
  }

  Future<void> clear() async {
    _shots = [];
    await _persist();
    await _clearAllComparisonNotes();
    notifyListeners();
  }

  Future<void> _removeComparisonNotesFor(String shotId) async {
    final keys = _prefs.getKeys().where((key) {
      if (!key.startsWith('crema.comparison.note.')) return false;
      final pair = key.substring('crema.comparison.note.'.length).split('__');
      return pair.contains(shotId);
    }).toList();
    for (final key in keys) {
      await _prefs.remove(key);
    }
  }

  Future<void> _clearAllComparisonNotes() async {
    final keys = _prefs
        .getKeys()
        .where((key) => key.startsWith('crema.comparison.note.'))
        .toList();
    for (final key in keys) {
      await _prefs.remove(key);
    }
  }

  Future<void> restoreDemo() async {
    _shots = _seed();
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    await _prefs.setString(_key, jsonEncode(_shots.map((s) => s.toJson()).toList()));
  }

  List<Shot> _seed() {
    final now = DateTime.now();
    final specs = <_SeedSpec>[
      _SeedSpec(daysAgo: 1, hour: 7, minute: 42, dose: 18, yield: 36.1, duration: 27.4, crema: 4, color: 1, tastes: ['Sweet', 'Balanced'], note: 'Honey, cocoa, clean finish.'),
      _SeedSpec(daysAgo: 2, hour: 8, minute: 10, dose: 18, yield: 34.3, duration: 22.1, crema: 3, color: 1, tastes: ['Sour'], note: 'A touch quick. Grind finer next time.'),
      _SeedSpec(daysAgo: 3, hour: 7, minute: 55, dose: 18, yield: 35.7, duration: 37.4, crema: 3, color: 2, tastes: ['Bitter'], note: 'Slow finish, slightly bitter.'),
      _SeedSpec(daysAgo: 5, hour: 8, minute: 25, dose: 18, yield: 23.6, duration: 24.0, crema: 2, color: 0, tastes: ['Sour', 'Fruity'], note: 'Short yield, bright and thin.'),
      _SeedSpec(daysAgo: 7, hour: 7, minute: 30, dose: 18, yield: 49.8, duration: 29.6, crema: 5, color: 3, tastes: ['Bitter', 'Chocolate'], note: 'Long lungo. Bitter finish.'),
      _SeedSpec(daysAgo: 9, hour: 9, minute: 5, dose: 18, yield: 36.4, duration: 28.2, crema: 4, color: 1, tastes: ['Balanced', 'Chocolate'], note: 'Dialled in nicely.'),
      _SeedSpec(daysAgo: 12, hour: 8, minute: 0, dose: 18, yield: 35.9, duration: 26.3, crema: 3, color: 2, tastes: ['Sweet'], note: 'Solid morning shot.'),
    ];

    return specs.map((s) {
      final date = DateTime(now.year, now.month, now.day, s.hour, s.minute)
          .subtract(Duration(days: s.daysAgo));
      final curve = _curve(duration: s.duration, yieldGrams: s.yield);
      final firstDrop = 2.6 + (s.dose - 18) * 0.1;
      final peak = curve.fold<double>(0, (m, e) => math.max(m, e.flow));
      return Shot(
        id: 'seed-${date.millisecondsSinceEpoch}',
        date: date,
        dose: s.dose,
        yieldGrams: s.yield,
        duration: s.duration,
        ratio: s.yield / s.dose,
        avgFlow: s.yield / s.duration,
        peakFlow: peak,
        firstDrop: firstDrop,
        preinfusion: firstDrop,
        diagnosis: Shot.classify(
          dose: s.dose,
          yieldGrams: s.yield,
          duration: s.duration,
          avgFlow: s.yield / s.duration,
        ),
        target: s.dose * 2,
        cremaScore: s.crema,
        cremaColor: s.color,
        tastes: s.tastes,
        note: s.note,
        curve: curve,
        demo: true,
      );
    }).toList();
  }

  /// Generates a plausible 10 Hz-ish extraction curve that integrates to
  /// [yieldGrams] over [duration].
  static List<FlowSample> _curve({required double duration, required double yieldGrams}) {
    const step = 0.35;
    final raw = <FlowSample>[];
    double weight = 0;
    for (double t = 0; t <= duration + 0.001; t += step) {
      double flow;
      if (t < 2.6) {
        flow = 0.02;
      } else if (t < 4.2) {
        flow = ((t - 2.6) / 1.6) * 2.6;
      } else {
        final p = ((t - 4.2) / math.max(1, duration - 4.2)).clamp(0.0, 1.0);
        flow = 2.6 - 0.7 * p + math.sin(t * 1.9) * 0.07;
      }
      raw.add(FlowSample(t: t, weight: weight, flow: flow));
      weight += flow * step;
    }
    if (raw.isEmpty) raw.add(const FlowSample(t: 0, weight: 0, flow: 0));
    final scale = yieldGrams / math.max(0.001, weight);
    double w = 0;
    return raw.map((s) {
      w = (s.weight * scale).clamp(0, yieldGrams);
      return FlowSample(t: s.t, weight: w, flow: s.flow * scale);
    }).toList();
  }
}

class _SeedSpec {
  const _SeedSpec({
    required this.daysAgo,
    required this.hour,
    required this.minute,
    required this.dose,
    required this.yield,
    required this.duration,
    required this.crema,
    required this.color,
    required this.tastes,
    required this.note,
  });

  final int daysAgo;
  final int hour;
  final int minute;
  final double dose;
  final double yield;
  final double duration;
  final int crema;
  final int color;
  final List<String> tastes;
  final String note;
}
