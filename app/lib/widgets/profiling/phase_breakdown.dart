import 'package:flutter/material.dart';

import '../../analysis/extraction_analyzer.dart';
import '../../l10n/app_strings.dart';
import '../../l10n/localization.dart';
import '../../models/time_series.dart';
import '../../theme/app_theme.dart';
import 'chart_legend.dart';

/// Five-phase extraction breakdown built from [ExtractionAnalysis]. Shows
/// measured durations and target metrics with verdicts; unconfirmed phases
/// keep placeholders and explain that measured data was insufficient.
class PhaseBreakdown extends StatelessWidget {
  const PhaseBreakdown({super.key, required this.analysis});

  final ExtractionAnalysis analysis;

  static const _order = <ExtractionState>[
    ExtractionState.preInfusion,
    ExtractionState.pressureBuildUp,
    ExtractionState.mainExtraction,
    ExtractionState.decliningFlow,
    ExtractionState.complete,
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final anyUnconfirmed = _order.any(
      (phase) =>
          analysis.phaseResult(phase).verdict == PhaseVerdict.unconfirmed,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _order.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _PhaseRow(
            result: analysis.phaseResult(_order[i]),
            analysis: analysis,
            strings: s,
          ),
        ],
        if (anyUnconfirmed) ...[
          const SizedBox(height: 8),
          Text(
            s.phaseUnconfirmedNote,
            style: AppType.caption.copyWith(
              fontSize: 9.5,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }
}

class _PhaseRow extends StatelessWidget {
  const _PhaseRow({
    required this.result,
    required this.analysis,
    required this.strings,
  });

  final PhaseResult result;
  final ExtractionAnalysis analysis;
  final AppStrings strings;

  Color get _verdictColor {
    switch (result.verdict) {
      case PhaseVerdict.onTarget:
        return AppColors.good;
      case PhaseVerdict.offTarget:
        return ProfilingColors.critical;
      case PhaseVerdict.pending:
      case PhaseVerdict.unconfirmed:
        return AppColors.textMuted;
    }
  }

  String get _verdictLabel {
    switch (result.verdict) {
      case PhaseVerdict.onTarget:
        return strings.verdictOnTarget;
      case PhaseVerdict.offTarget:
        return strings.verdictOffTarget;
      case PhaseVerdict.pending:
        return result.inProgress
            ? strings.verdictInProgress
            : strings.verdictPending;
      case PhaseVerdict.unconfirmed:
        return strings.verdictUnconfirmed;
    }
  }

  String _seconds(double? value) =>
      value == null ? strings.unavailableValue : '${value.toStringAsFixed(1)} s';

  String _trim(double value) => value % 1 == 0
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  String _actual(ExtractionState phase) {
    final value = result.actualTarget;
    if (value == null) return strings.unavailableValue;
    switch (phase) {
      case ExtractionState.preInfusion:
      case ExtractionState.complete:
        return '${value.toStringAsFixed(1)} g';
      case ExtractionState.pressureBuildUp:
      case ExtractionState.mainExtraction:
      case ExtractionState.decliningFlow:
        return '${value.toStringAsFixed(2)} g/s';
      case ExtractionState.idle:
        return strings.unavailableValue;
    }
  }

  bool get _showActual {
    final verdict = result.verdict;
    return result.confirmed ||
        result.inProgress ||
        verdict == PhaseVerdict.onTarget ||
        verdict == PhaseVerdict.offTarget;
  }

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final phase = result.phase;
    final cfg = analysis.profile.configFor(phase);
    final accent = _verdictColor;
    final off = result.verdict == PhaseVerdict.offTarget;
    final active = result.inProgress;
    final showActual = _showActual;
    final goal = s.phaseGoal(
      cfg.target.toStringAsFixed(phase == ExtractionState.preInfusion ||
              phase == ExtractionState.complete
          ? 1
          : 2),
      s.phaseUnit(phase),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
      decoration: BoxDecoration(
        color: off
            ? ProfilingColors.critical.withValues(alpha: 0.07)
            : AppColors.white06,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: off
              ? ProfilingColors.critical.withValues(alpha: 0.28)
              : active
                  ? AppColors.amber.withValues(alpha: 0.24)
                  : AppColors.strokeSoft,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  s.phaseName(phase),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent.withValues(alpha: 0.22)),
                ),
                child: Text(
                  _verdictLabel,
                  maxLines: 1,
                  style: AppType.caption.copyWith(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                    color: off ? ProfilingColors.critical : accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: _Cell(
                  label: s.phaseDurationLabel,
                  value: _seconds(result.duration),
                  muted: result.duration == null,
                ),
              ),
              Expanded(
                child: _Cell(
                  label: s.phaseMeasuredLabel,
                  value: showActual ? _actual(phase) : s.unavailableValue,
                  muted: !showActual,
                ),
              ),
              Expanded(
                flex: 2,
                child: _Cell(
                  label: s.phaseTargetWindowLabel,
                  value: '${_trim(cfg.minSeconds)}–${_trim(cfg.maxSeconds)} s',
                  muted: false,
                  trailing: goal,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.label,
    required this.value,
    required this.muted,
    this.trailing,
  });

  final String label;
  final String value;
  final bool muted;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.label.copyWith(fontSize: 7, letterSpacing: 0.8),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            trailing == null ? value : '$value · $trailing',
            maxLines: 1,
            style: AppType.mono.copyWith(
              fontSize: 11,
              color: muted ? AppColors.textMuted : AppColors.cream,
            ),
          ),
        ),
      ],
    );
  }
}
