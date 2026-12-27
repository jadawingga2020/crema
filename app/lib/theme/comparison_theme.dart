import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Visual tokens for the Shot Comparison screen, harmonized with the warm
/// espresso palette in [AppColors] while keeping Shot B blue distinct from
/// Shot A amber on overlay charts.
abstract class ComparisonColors {
  static const bg = AppColors.bg;
  static const panel = AppColors.surface;
  static const panel2 = AppColors.surfaceHigh;
  static const line = Color(0xFF2B241D);
  static const controlBorder = Color(0xFF3A3128);
  static const controlBg = Color(0xFF241E18);

  static const text = AppColors.cream;
  static const muted = AppColors.textMuted;
  static const soft = AppColors.textSecondary;

  static const amber = AppColors.amber;
  static const blue = Color(0xFF72A9DB);
  static const green = AppColors.good;
  static const red = AppColors.bad;

  static const chartBg = Color(0xFF100E0C);
  static const chartBorder = Color(0xFF28221C);
  static const inputLine = Color(0xFF2E2720);
  static const chartGrid = Color(0xFF26201A);
  static const chartText = AppColors.textMuted;
  static const marker = Color(0xFFB3A99B);
  static const markerText = AppColors.cream;

  static const tagBg = Color(0xFF2E241A);
  static const tagText = AppColors.amberSoft;

  static const pillActiveBorder = Color(0xFF7C5A33);
  static const pillActiveBg = Color(0xFF2A2016);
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
