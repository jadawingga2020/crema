import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Warm, low-light palette inspired by espresso and crema.
abstract class AppColors {
  static const bg = Color(0xFF0A0908);
  static const bgSoft = Color(0xFF12100D);
  static const surface = Color(0xFF171410);
  static const surfaceHigh = Color(0xFF1F1A14);

  static const cream = Color(0xFFF7F1E6);
  static const textSecondary = Color(0xFFA89E90);
  static const textMuted = Color(0xFF8E8477);

  static const amber = Color(0xFFE9A24A);
  static const amberSoft = Color(0xFFF5C982);
  static const amberDeep = Color(0xFFB96E2E);
  static const crema = Color(0xFFD08A4F);

  static const good = Color(0xFFA3C795);
  static const warn = Color(0xFFE6B56C);
  static const bad = Color(0xFFE07E69);
  static const cool = Color(0xFF8FB3C9);

  static const stroke = Color(0x14FFFFFF);
  static const strokeSoft = Color(0x0DFFFFFF);
  static const strokeStrong = Color(0x26FFFFFF);

  static const white70 = Color(0xB3FFFFFF);
  static const white54 = Color(0x8AFFFFFF);
  static const white38 = Color(0x61FFFFFF);
  static const white24 = Color(0x3DFFFFFF);
  static const white12 = Color(0x1FFFFFFF);
  static const white06 = Color(0x0FFFFFFF);
}

abstract class AppGradients {
  static const amber = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF8D199), Color(0xFFE9A24A), Color(0xFFC1722D)],
  );

  static const amberSoft = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF7CD8B), Color(0xFFE9A24A)],
  );

  static const surface = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x12FFFFFF), Color(0x06FFFFFF)],
  );

  static const goldText = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFBE3B6), Color(0xFFE9A24A)],
  );

  static const flowArea = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x55E9A24A), Color(0x11E9A24A), Color(0x00E9A24A)],
  );
}

abstract class AppType {
  /// Inter has no Thai glyphs, so Thai falls back to the bundled Noto Sans
  /// Thai family before the platform font collection.
  static const thaiFallback = ['NotoSansThai'];

  static const display = TextStyle(
    fontFamily: 'InterDisplay',
    fontFamilyFallback: thaiFallback,
    color: AppColors.cream,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const h1 = TextStyle(
    fontFamily: 'InterDisplay',
    fontFamilyFallback: thaiFallback,
    color: AppColors.cream,
    fontSize: 34,
    height: 1.1,
    letterSpacing: -1.1,
    fontWeight: FontWeight.w600,
  );

  static const h2 = TextStyle(
    fontFamily: 'InterDisplay',
    fontFamilyFallback: thaiFallback,
    color: AppColors.cream,
    fontSize: 26,
    height: 1.15,
    letterSpacing: -0.8,
    fontWeight: FontWeight.w600,
  );

  static const h3 = TextStyle(
    fontFamily: 'InterDisplay',
    fontFamilyFallback: thaiFallback,
    color: AppColors.cream,
    fontSize: 20,
    height: 1.2,
    letterSpacing: -0.4,
    fontWeight: FontWeight.w600,
  );

  static const body = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: thaiFallback,
    color: AppColors.cream,
    fontSize: 14.5,
    height: 1.45,
    fontWeight: FontWeight.w400,
  );

  static const bodySoft = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: thaiFallback,
    color: AppColors.textSecondary,
    fontSize: 13.5,
    height: 1.45,
    fontWeight: FontWeight.w400,
  );

  static const caption = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: thaiFallback,
    color: AppColors.textSecondary,
    fontSize: 12,
    height: 1.35,
    fontWeight: FontWeight.w400,
  );

  static const label = TextStyle(
    fontFamily: 'Inter',
    fontFamilyFallback: thaiFallback,
    color: AppColors.textMuted,
    fontSize: 10.5,
    height: 1.2,
    letterSpacing: 1.2,
    fontWeight: FontWeight.w600,
  );

  static const number = TextStyle(
    fontFamily: 'InterDisplay',
    fontFamilyFallback: thaiFallback,
    color: AppColors.cream,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
    letterSpacing: -1.2,
  );

  static const mono = TextStyle(
    fontFamily: 'InterDisplay',
    fontFamilyFallback: thaiFallback,
    color: AppColors.cream,
    fontWeight: FontWeight.w500,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

abstract class AppTheme {
  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Inter',
      fontFamilyFallback: AppType.thaiFallback,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: AppColors.bg,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.amber,
        onPrimary: Color(0xFF231505),
        secondary: AppColors.crema,
        onSecondary: Color(0xFF231505),
        surface: AppColors.surface,
        onSurface: AppColors.cream,
        error: AppColors.bad,
        onError: Color(0xFF2A0E09),
      ),
      splashFactory: InkSparkle.splashFactory,
      highlightColor: Colors.transparent,
      splashColor: AppColors.white06,
      hoverColor: AppColors.white06,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: 'Inter',
        fontFamilyFallback: AppType.thaiFallback,
        bodyColor: AppColors.cream,
        displayColor: AppColors.cream,
      ),
      iconTheme: const IconThemeData(color: AppColors.cream, size: 22),
      dividerTheme: const DividerThemeData(color: AppColors.stroke, thickness: 1),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.surfaceHigh,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceHigh,
        contentTextStyle: AppType.body.copyWith(fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.amber.withValues(alpha: 0.55);
          }
          return AppColors.white12;
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.cream;
          return AppColors.white54;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.amber,
        inactiveTrackColor: AppColors.white12,
        thumbColor: AppColors.cream,
        overlayColor: AppColors.amber.withValues(alpha: 0.12),
        trackHeight: 3,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.amber,
        linearTrackColor: AppColors.white12,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.amber,
        selectionColor: AppColors.amber.withValues(alpha: 0.25),
        selectionHandleColor: AppColors.amber,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
