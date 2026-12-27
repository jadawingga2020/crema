import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../analysis/extraction_analyzer.dart';
import '../l10n/localization.dart';
import '../models/shot.dart';
import '../models/time_series.dart';
import '../services/ble/scale_controller.dart';
import '../state/brew_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/app_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/profiling/flow_window_control.dart';
import '../widgets/profiling/graph_card.dart';
import '../widgets/profiling/metrics_grid.dart';
import '../widgets/profiling/phase_breakdown.dart';
import 'profile_sheet.dart';

/// Extraction Lab: weight, flow and pressure graphs, phase breakdown and
/// professional metrics for either the live shot or a saved [Shot].
class ExtractionLabScreen extends StatelessWidget {
  const ExtractionLabScreen({super.key, this.shot});

  /// When null the screen follows the live [BrewController] shot. A saved
  /// shot is replayed from its own time-series (or legacy curve) using the
  /// user's active profile and flow window.
  final Shot? shot;

  bool get _isLive => shot == null;

  ExtractionAnalysis _analysisOf(BrewController brew) {
    final saved = shot;
    if (saved == null) return brew.liveAnalysis;
    return ExtractionAnalyzer.forShot(
      saved,
      profile: brew.profile,
      flowWindowSeconds: brew.flowWindowSeconds,
    );
  }

  DateTime? _dateOf(BrewController brew) {
    final saved = shot;
    if (saved != null) return saved.date;
    return null;
  }

  double _doseOf(BrewController brew) {
    final saved = shot;
    return saved?.dose ?? brew.dose;
  }

  Future<void> _openProfile(BuildContext context) async {
    await showProfileSheet(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final brew = context.watch<BrewController>();
    final scale = context.watch<ScaleController>();
    final analysis = _analysisOf(brew);
    final metrics = analysis.metrics(dose: _doseOf(brew));
    final bottom = MediaQuery.paddingOf(context).bottom;
    final canPop = Navigator.of(context).canPop();
    final live = _isLive;
    final date = _dateOf(brew);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackground(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 8, 20, 28 + bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _CircleButton(
                      icon: canPop ? LucideIcons.arrowLeft : LucideIcons.x,
                      onTap: () {
                        if (canPop) {
                          Navigator.of(context).maybePop();
                        } else {
                          Navigator.of(context).maybePop();
                        }
                      },
                    ),
                    const Spacer(),
                    Text(
                      s.extractionLab,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    _CircleButton(
                      icon: LucideIcons.slidersHorizontal,
                      onTap: () => _openProfile(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  s.profilingKicker,
                  style: AppType.label.copyWith(
                    fontSize: 9,
                    letterSpacing: 2.2,
                    color: AppColors.amber,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  s.extractionLab,
                  style: AppType.h1.copyWith(fontSize: 30),
                ),
                const SizedBox(height: 5),
                Text(
                  live ? s.labLiveSubtitle : s.labSavedSubtitle,
                  style: AppType.caption.copyWith(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                _StatusRow(
                  analysis: analysis,
                  live: live,
                  scale: scale,
                  date: date,
                ),
                const SizedBox(height: 12),
                ExtractionGraphCard(
                  analysis: analysis,
                  live: live,
                  targetYield: shot != null
                      ? (shot!.target > 0 ? shot!.target : shot!.dose * 2.0)
                      : brew.target,
                  firstDripTime: shot != null
                      ? (shot!.firstDrop > 0 ? shot!.firstDrop : null)
                      : brew.firstDripTime,
                ),
                const SizedBox(height: 12),
                GlassCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                  radius: 20,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _FlowStat(
                              label: s.averageFlowRate,
                              value: metrics.averageFlow == null
                                  ? s.unavailableValue
                                  : '${metrics.averageFlow!.toStringAsFixed(2)} g/s',
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 26,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            color: AppColors.stroke,
                          ),
                          Expanded(
                            child: _FlowStat(
                              label: s.peakFlowRate,
                              value: metrics.peakFlow == null
                                  ? s.unavailableValue
                                  : '${metrics.peakFlow!.toStringAsFixed(2)} g/s',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const _SoftDivider(),
                      const SizedBox(height: 10),
                      FlowWindowControl(
                        value: brew.flowWindowSeconds,
                        onChanged: brew.setFlowWindow,
                        showTitle: true,
                        showHint: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.extractionPhases,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.h3.copyWith(fontSize: 18),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _PillButton(
                      key: const ValueKey('lab-edit-profile'),
                      icon: LucideIcons.slidersHorizontal,
                      label: s.editProfile,
                      onTap: () => _openProfile(context),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                PhaseBreakdown(analysis: analysis),
                if (!analysis.hasPressure) ...[
                  const SizedBox(height: 9),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          LucideIcons.info,
                          size: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          s.pressureInferredNote,
                          style: AppType.caption.copyWith(
                            fontSize: 9.5,
                            height: 1.35,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  s.professionalMetrics,
                  style: AppType.h3.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 9),
                ProfessionalMetricsGrid(metrics: metrics),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.analysis,
    required this.live,
    required this.scale,
    required this.date,
  });

  final ExtractionAnalysis analysis;
  final bool live;
  final ScaleController scale;
  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final source = analysis.source ??
        (live && scale.isDemo ? DataSource.demoScale : null);
    final simulated = source == DataSource.demoScale;
    final accent = simulated ? AppColors.amber : AppColors.good;
    final label = source == null
        ? (live ? s.dataWaiting : s.dataNoSource)
        : simulated
            ? s.dataSimulated
            : s.dataMeasured;
    final detail = source == DataSource.demoScale
        ? s.dataDemoScale
        : source == DataSource.bleScale
            ? s.dataBleScale
            : null;

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.24)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppType.caption.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: simulated ? AppColors.amberSoft : AppColors.good,
                ),
              ),
            ],
          ),
        ),
        if (detail != null)
          Text(
            detail,
            style: AppType.caption.copyWith(
              fontSize: 10,
              color: AppColors.textMuted,
            ),
          ),
        if (date != null)
          Text(
            formatShotDate(date!, language: s.language),
            style: AppType.caption.copyWith(
              fontSize: 10,
              color: AppColors.textMuted,
            ),
          ),
      ],
    );
  }
}

class _FlowStat extends StatelessWidget {
  const _FlowStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.label.copyWith(fontSize: 10, letterSpacing: 0.8),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: AppType.mono.copyWith(fontSize: 16),
          ),
        ),
      ],
    );
  }
}

class _SoftDivider extends StatelessWidget {
  const _SoftDivider();

  @override
  Widget build(BuildContext context) {
    return Container(height: 1, color: AppColors.strokeSoft);
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 6, 10, 6),
        decoration: BoxDecoration(
          color: AppColors.amber.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.amber.withValues(alpha: 0.26)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: AppColors.amberSoft),
            const SizedBox(width: 5),
            Text(
              label,
              maxLines: 1,
              style: AppType.caption.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.amberSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.white06,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.stroke),
        ),
        child: Icon(icon, size: 17, color: AppColors.textSecondary),
      ),
    );
  }
}
