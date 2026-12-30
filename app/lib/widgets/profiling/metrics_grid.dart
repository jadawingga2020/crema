import 'package:flutter/material.dart';

import '../../analysis/extraction_analyzer.dart';
import '../../l10n/localization.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';

/// Professional metrics grid. Every value is nullable in [ExtractionMetrics];
/// unsupported values render a muted placeholder instead of an invented number.
class ProfessionalMetricsGrid extends StatelessWidget {
  const ProfessionalMetricsGrid({super.key, required this.metrics});

  final ExtractionMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ratio = metrics.brewRatio;
    final entries = <_MetricEntry>[
      _MetricEntry(
        label: s.metricExtractionTime,
        value: metrics.extractionTime?.toStringAsFixed(1),
        unit: 's',
      ),
      _MetricEntry(
        label: s.metricDose,
        value: metrics.dose?.toStringAsFixed(1),
        unit: 'g',
      ),
      _MetricEntry(
        label: s.metricYield,
        value: metrics.yieldGrams?.toStringAsFixed(1),
        unit: 'g',
      ),
      _MetricEntry(
        label: s.metricBrewRatio,
        value: ratio == null ? null : formatBrewRatio(ratio),
        unit: '',
      ),
      _MetricEntry(
        label: s.metricAverageFlow,
        value: metrics.averageFlow?.toStringAsFixed(2),
        unit: 'g/s',
      ),
      _MetricEntry(
        label: s.metricPeakFlow,
        value: metrics.peakFlow?.toStringAsFixed(2),
        unit: 'g/s',
      ),
      _MetricEntry(
        label: s.metricPressure,
        value: metrics.pressure?.toStringAsFixed(1),
        unit: 'bar',
      ),
      _MetricEntry(
        label: s.metricPreInfusionDuration,
        value: metrics.preInfusionDuration?.toStringAsFixed(1),
        unit: 's',
      ),
      _MetricEntry(
        label: s.metricBrewingDuration,
        value: metrics.brewingDuration?.toStringAsFixed(1),
        unit: 's',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 8.0;
        final width = constraints.maxWidth;
        final cellWidth = (width - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final entry in entries)
              SizedBox(
                width: cellWidth,
                child: _MetricCell(entry: entry),
              ),
          ],
        );
      },
    );
  }
}

class _MetricEntry {
  const _MetricEntry({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String? value;
  final String unit;
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({required this.entry});

  final _MetricEntry entry;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final value = entry.value;
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 10, 9),
      decoration: BoxDecoration(
        color: AppColors.white06,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.strokeSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.label.copyWith(fontSize: 8, letterSpacing: 0.9),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: value ?? s.unavailableValue,
                    style: AppType.mono.copyWith(
                      fontSize: 16,
                      color: value == null
                          ? AppColors.textMuted
                          : AppColors.cream,
                    ),
                  ),
                  if (value != null && entry.unit.isNotEmpty)
                    TextSpan(
                      text: ' ${entry.unit}',
                      style: AppType.caption.copyWith(
                        fontSize: 9.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                ],
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}
