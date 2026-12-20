import 'package:flutter/material.dart';

import '../../analysis/flow_rate_calculator.dart';
import '../../l10n/localization.dart';
import '../../theme/app_theme.dart';

/// Slider that tunes the trailing window used to derive flow from weight.
/// Shorter windows react faster; longer windows filter scale noise.
class FlowWindowControl extends StatelessWidget {
  const FlowWindowControl({
    super.key,
    required this.value,
    required this.onChanged,
    this.showTitle = true,
    this.showHint = true,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final bool showTitle;
  final bool showHint;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final normalized = FlowRateCalculator.normalizeWindow(value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (showTitle)
              Expanded(
                child: Text(
                  s.flowWindowTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label.copyWith(fontSize: 9, letterSpacing: 1),
                ),
              )
            else
              const Spacer(),
            const SizedBox(width: 8),
            Text(
              '${normalized.toStringAsFixed(2)} s',
              key: const ValueKey('flow-window-value'),
              style: AppType.mono.copyWith(
                fontSize: 12.5,
                color: AppColors.amberSoft,
              ),
            ),
          ],
        ),
        if (showHint) ...[
          const SizedBox(height: 2),
          Text(
            s.flowWindowHint,
            style: AppType.caption.copyWith(
              fontSize: 9.5,
              height: 1.3,
              color: AppColors.textMuted,
            ),
          ),
        ],
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 2.5,
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 7,
              elevation: 0,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
          ),
          child: Slider(
            key: const ValueKey('flow-window-slider'),
            value: normalized,
            min: FlowRateCalculator.minWindowSeconds,
            max: FlowRateCalculator.maxWindowSeconds,
            divisions: 10,
            label: '${normalized.toStringAsFixed(2)} s',
            onChanged: (next) {
              final clean = FlowRateCalculator.normalizeWindow(next);
              if ((clean - normalized).abs() > 0.001) onChanged(clean);
            },
          ),
        ),
        Row(
          children: [
            Text(
              '${FlowRateCalculator.minWindowSeconds.toStringAsFixed(1)} s',
              style: AppType.caption.copyWith(
                fontSize: 8.5,
                color: AppColors.textMuted,
              ),
            ),
            const Spacer(),
            Text(
              '${FlowRateCalculator.maxWindowSeconds.toStringAsFixed(1)} s',
              style: AppType.caption.copyWith(
                fontSize: 8.5,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
