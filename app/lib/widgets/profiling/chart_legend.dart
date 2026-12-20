import 'package:flutter/material.dart';

import '../../l10n/localization.dart';
import '../../theme/app_theme.dart';

/// Fixed series colours for the professional extraction graphs.
abstract class ProfilingColors {
  /// Weight — amber.
  static const weight = Color(0xFFE9A24A);

  /// Flow rate — blue.
  static const flow = Color(0xFF57A8FF);

  /// Pressure — green (only drawn from real sensor readings).
  static const pressure = Color(0xFF5FCB8A);

  /// Target range — grey.
  static const target = Color(0xFF9AA0A6);

  /// Critical markers — red.
  static const critical = Color(0xFFE5484D);

  static const panel = Color(0xFF0D0B09);
  static const grid = Color(0x12FFFFFF);
  static const gridStrong = Color(0x24FFFFFF);
}

class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        _LegendItem(
          label: s.legendWeight,
          swatch: _line(ProfilingColors.weight),
        ),
        _LegendItem(
          label: s.legendFlow,
          swatch: _line(ProfilingColors.flow),
        ),
        _LegendItem(
          label: s.legendPressure,
          swatch: _line(ProfilingColors.pressure),
        ),
        _LegendItem(
          label: s.legendTarget,
          swatch: _band(),
        ),
        _LegendItem(
          label: s.legendCritical,
          swatch: _dot(ProfilingColors.critical),
        ),
      ],
    );
  }

  Widget _line(Color color) => Container(
        width: 14,
        height: 3,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      );

  Widget _band() => Container(
        width: 14,
        height: 8,
        decoration: BoxDecoration(
          color: ProfilingColors.target.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: ProfilingColors.target.withValues(alpha: 0.50),
            width: 0.8,
          ),
        ),
      );

  Widget _dot(Color color) => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.label, required this.swatch});

  final String label;
  final Widget swatch;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        swatch,
        const SizedBox(width: 5),
        Text(
          label,
          style: AppType.caption.copyWith(
            fontSize: 9.5,
            color: AppColors.textMuted,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}
