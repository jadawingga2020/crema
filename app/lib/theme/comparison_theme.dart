import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Visual tokens for the V23 Shot Comparison screen, taken from the
/// `crema_v23_shot_comparison.html` reference. Kept separate from the warm
/// home/history palette so the comparison screen stays faithful to the lock.
abstract class ComparisonColors {
  static const bg = Color(0xFF0D0E10);
  static const panel = Color(0xFF17191C);
  static const panel2 = Color(0xFF1D2024);
  static const line = Color(0xFF30343A);
  static const controlBorder = Color(0xFF3B4149);
  static const controlBg = Color(0xFF25292E);

  static const text = Color(0xFFF2F0EB);
  static const muted = Color(0xFF969BA3);
  static const soft = Color(0xFFC8C4BB);

  static const amber = Color(0xFFD8A45B);
  static const blue = Color(0xFF78A9D5);
  static const green = Color(0xFF8EBC9B);
  static const red = Color(0xFFD98A80);

  static const chartBg = Color(0xFF121417);
  static const chartBorder = Color(0xFF292D32);
  static const inputLine = Color(0xFF2A2E33);
  static const chartGrid = Color(0xFF292E34);
  static const chartText = Color(0xFF818791);
  static const marker = Color(0xFFAEB4BC);
  static const markerText = Color(0xFFC5C9CF);

  static const tagBg = Color(0xFF332B21);
  static const tagText = Color(0xFFC6B59E);

  static const pillActiveBorder = Color(0xFF756044);
  static const pillActiveBg = Color(0xFF2A241D);
}

abstract class ComparisonType {
  static const body = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: AppType.thaiFallback,
    color: ComparisonColors.text,
    fontSize: 14,
    height: 1.45,
    fontWeight: FontWeight.w400,
  );

  static const label = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: AppType.thaiFallback,
    color: ComparisonColors.muted,
    fontSize: 10,
    letterSpacing: 1.1,
    fontWeight: FontWeight.w800,
  );

  static const caption = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: AppType.thaiFallback,
    color: ComparisonColors.muted,
    fontSize: 11,
    height: 1.35,
    fontWeight: FontWeight.w400,
  );

  static const number = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: AppType.thaiFallback,
    color: ComparisonColors.text,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const heroTitle = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: AppType.thaiFallback,
    color: ComparisonColors.text,
    fontSize: 34,
    height: 1.1,
    letterSpacing: -1.1,
    fontWeight: FontWeight.w700,
  );

  static const sectionTitle = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: AppType.thaiFallback,
    color: ComparisonColors.text,
    fontSize: 16,
    height: 1.25,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w700,
  );

  static const cardTitle = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: AppType.thaiFallback,
    color: ComparisonColors.text,
    fontSize: 14,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );
}
