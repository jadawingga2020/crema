import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../l10n/app_language.dart';

String formatDuration(double seconds) {
  final safe = math.max(0.0, seconds);
  final minutes = (safe ~/ 60).toString().padLeft(2, '0');
  final secs = (safe % 60).toStringAsFixed(1).padLeft(4, '0');
  return '$minutes:$secs';
}

String formatSeconds(double seconds) => '${seconds.toStringAsFixed(1)}s';

String formatRatio(double dose, double yieldGrams) {
  if (dose <= 0) return '1:0.0';
  return '1:${(yieldGrams / dose).toStringAsFixed(1)}';
}

/// Formats a brew ratio number cleanly: keeps 1 decimal for values like
/// `1.5`, `2.0`, `1.8` and shows 2 decimals when non-zero (e.g. `1.85`).
String formatRatioNumber(double ratio) {
  final safe = ratio.isFinite && ratio >= 0 ? ratio : 0.0;
  final two = safe.toStringAsFixed(2);
  return two.endsWith('0') ? two.substring(0, two.length - 1) : two;
}

String formatBrewRatio(double ratio) => '1:${formatRatioNumber(ratio)}';

const _thaiDays = ['จ.', 'อ.', 'พ.', 'พฤ.', 'ศ.', 'ส.', 'อา.'];
const _thaiMonths = [
  'ม.ค.',
  'ก.พ.',
  'มี.ค.',
  'เม.ย.',
  'พ.ค.',
  'มิ.ย.',
  'ก.ค.',
  'ส.ค.',
  'ก.ย.',
  'ต.ค.',
  'พ.ย.',
  'ธ.ค.',
];

String formatShotDate(DateTime date, {AppLanguage language = AppLanguage.en}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = today.difference(day).inDays;
  final time = DateFormat('HH:mm').format(date);
  if (language == AppLanguage.th) {
    if (diff == 0) return 'วันนี้ · $time';
    if (diff == 1) return 'เมื่อวาน · $time';
    final weekday = _thaiDays[date.weekday - 1];
    final month = _thaiMonths[date.month - 1];
    return '$weekday ${date.day} $month · $time';
  }
  if (diff == 0) return 'Today · $time';
  if (diff == 1) return 'Yesterday · $time';
  return '${DateFormat('EEE d MMM').format(date)} · $time';
}

String formatShortDate(DateTime date, {AppLanguage language = AppLanguage.en}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = today.difference(day).inDays;
  if (language == AppLanguage.th) {
    if (diff == 0) return 'วันนี้';
    if (diff == 1) return 'เมื่อวาน';
    return '${date.day} ${_thaiMonths[date.month - 1]}';
  }
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return DateFormat('d MMM').format(date);
}
