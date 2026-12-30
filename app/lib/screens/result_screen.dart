import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../l10n/localization.dart';
import '../models/shot.dart';
import '../services/shot_repository.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/app_background.dart';
import '../widgets/diagnosis_badge.dart';
import '../widgets/flow_chart.dart';
import '../widgets/glass_card.dart';
import '../widgets/gradient_button.dart';
import '../widgets/metric_tile.dart';
import 'extraction_lab_screen.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.shot});

  final Shot shot;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late Shot _shot;
  late final ShotRepository _repo;
  late final TextEditingController _note;
  Timer? _noteDebounce;

  @override
  void initState() {
    super.initState();
    _shot = widget.shot;
    _repo = context.read<ShotRepository>();
    _note = TextEditingController(text: _shot.note);
  }

  @override
  void dispose() {
    _flushNote(updateState: false);
    _note.dispose();
    super.dispose();
  }

  void _update(Shot next) {
    setState(() => _shot = next);
    _repo.update(next);
  }

  void _flushNote({bool updateState = true}) {
    _noteDebounce?.cancel();
    _noteDebounce = null;
    final trimmed = _note.text.trim();
    if (trimmed == _shot.note) return;
    final next = _shot.copyWith(note: trimmed);
    _shot = next;
    _repo.update(next);
    if (updateState && mounted) {
      setState(() {});
    }
  }

  void _saveNote(String value) {
    _noteDebounce?.cancel();
    _noteDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _flushNote();
    });
  }

  void _toggleTaste(String taste) {
    final tastes = [..._shot.tastes];
    if (tastes.contains(taste)) {
      tastes.remove(taste);
    } else {
      tastes.add(taste);
    }
    _update(_shot.copyWith(tastes: tastes));
  }

  Future<void> _copySummary() async {
    final s = context.strings;
    final text = s.copySummary(
      dose: _shot.dose,
      yieldGrams: _shot.yieldGrams,
      duration: _shot.totalDuration,
      ratio: formatRatio(_shot.dose, _shot.yieldGrams),
      diagnosis: s.diagnosisLabel(_shot.diagnosis),
      avgFlow: _shot.avgFlow,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.shotSummaryCopied)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final insets = MediaQuery.viewInsetsOf(context).bottom;
    final d = _shot.diagnosis;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _flushNote(updateState: false);
      },
      child: Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackground(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + bottom + insets),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _CircleIconButton(
                      icon: LucideIcons.arrowLeft,
                      onTap: () {
                        _flushNote();
                        Navigator.pop(context);
                      },
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.shotResult,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppType.body.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _CircleIconButton(
                      icon: LucideIcons.share,
                      onTap: _copySummary,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                GlassCard(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                  radius: 26,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      d.color.withValues(alpha: 0.13),
                      const Color(0x0AFFFFFF),
                      const Color(0x05FFFFFF),
                    ],
                  ),
                  borderColor: d.color.withValues(alpha: 0.18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          DiagnosisBadge(diagnosis: d),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              formatShotDate(
                                _shot.date,
                                language: s.language,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: AppType.caption.copyWith(
                                fontSize: 10.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        s.diagnosisHeadline(d),
                        style: AppType.h1.copyWith(fontSize: 30),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _shot.demo
                            ? s.demoShotSamples(_shot.curve.length)
                            : s.loggedFromScale,
                        style: AppType.caption.copyWith(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _HeroStat(
                              label: s.heroDose,
                              value: _shot.dose.toStringAsFixed(1),
                              unit: 'g',
                            ),
                          ),
                          _HeroDivider(),
                          Expanded(
                            child: _HeroStat(
                              label: s.heroYield,
                              value: _shot.yieldGrams.toStringAsFixed(1),
                              unit: 'g',
                            ),
                          ),
                          _HeroDivider(),
                          Expanded(
                            child: _HeroStat(
                              label: s.heroTime,
                              value: _shot.totalDuration.toStringAsFixed(1),
                              unit: 's',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        s.timeBreakdown(
                          _shot.preInfusionSeconds,
                          _shot.duration,
                        ),
                        style: AppType.caption.copyWith(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: MetricTile(
                        label: s.ratioTile,
                        value: formatRatio(_shot.dose, _shot.yieldGrams),
                        icon: LucideIcons.percent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: MetricTile(
                        label: s.avgFlowTile,
                        value: _shot.avgFlow.toStringAsFixed(1),
                        unit: 'g/s',
                        icon: LucideIcons.waves,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: MetricTile(
                        label: s.peakFlowTile,
                        value: _shot.peakFlow.toStringAsFixed(1),
                        unit: 'g/s',
                        icon: LucideIcons.activity,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: MetricTile(
                        label: s.preInfusionTile,
                        value: _shot.preInfusionSeconds.toStringAsFixed(1),
                        unit: 's',
                        icon: LucideIcons.timer,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                GlassCard(
                  padding: const EdgeInsets.fromLTRB(16, 15, 12, 10),
                  radius: 22,
                  child: Column(
                    children: [
                      SectionLabel(
                        s.extractionCurve,
                        trailing: Text(
                          '${(_shot.preInfusionSeconds + _shot.duration).toStringAsFixed(1)} s',
                          style: AppType.caption.copyWith(
                            fontSize: 10.5,
                            color: AppColors.textMuted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      FlowChart(samples: _shot.curve, height: 158),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            width: 14,
                            height: 6,
                            decoration: BoxDecoration(
                              color: AppColors.amber.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              s.targetFlowBand,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.caption.copyWith(
                                fontSize: 10.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                GlassCard(
                  key: const ValueKey('result-open-lab'),
                  padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
                  radius: 20,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ExtractionLabScreen(shot: _shot),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.amber.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.amber.withValues(alpha: 0.22),
                          ),
                        ),
                        child: const Icon(
                          LucideIcons.flaskConical,
                          size: 17,
                          color: AppColors.amberSoft,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.openExtractionLab,
                              style: AppType.body.copyWith(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.openLabSubtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.caption.copyWith(
                                fontSize: 10.5,
                                height: 1.3,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 17,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _AdviceCard(diagnosis: d),
                const SizedBox(height: 18),
                Text(s.cremaAndTaste, style: AppType.h3.copyWith(fontSize: 18)),
                const SizedBox(height: 4),
                Text(
                  s.optionalNotes,
                  style: AppType.caption.copyWith(
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 12),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  radius: 22,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(s.cremaColour, style: AppType.label),
                          const Spacer(),
                          Text(
                            _shot.cremaColor >= 0
                                ? s.cremaName(_shot.cremaColor)
                                : s.notSet,
                            style: AppType.caption.copyWith(
                              fontSize: 10.5,
                              color: _shot.cremaColor >= 0
                                  ? AppColors.textSecondary
                                  : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: List.generate(cremaSwatches.length, (i) {
                          final selected = _shot.cremaColor == i;
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _update(
                                _shot.copyWith(cremaColor: selected ? -1 : i),
                              );
                            },
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: Center(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: cremaSwatches[i],
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: selected
                                          ? AppColors.cream
                                          : Colors.white.withValues(alpha: 0.10),
                                      width: selected ? 2 : 1,
                                    ),
                                    boxShadow: [
                                      if (selected)
                                        BoxShadow(
                                          color: cremaSwatches[i]
                                              .withValues(alpha: 0.35),
                                          blurRadius: 12,
                                        ),
                                    ],
                                  ),
                                  child: selected
                                      ? const Icon(
                                          Icons.check_rounded,
                                          size: 18,
                                          color: Color(0xFF2A1908),
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.bodyQuality,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.label,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _shot.cremaScore > 0
                                ? '${_shot.cremaScore} / 5'
                                : s.notRated,
                            style: AppType.caption.copyWith(
                              fontSize: 10.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: List.generate(5, (i) {
                          final filled = i < _shot.cremaScore;
                          return Expanded(
                            child: Semantics(
                              button: true,
                              selected: filled,
                              label: '${s.bodyQuality} ${i + 1}/5',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  final next = _shot.cremaScore == i + 1
                                      ? 0
                                      : i + 1;
                                  _update(_shot.copyWith(cremaScore: next));
                                },
                                child: Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    0,
                                    16,
                                    i == 4 ? 0 : 6,
                                    16,
                                  ),
                                  child: Container(
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: filled
                                          ? AppColors.amber
                                          : AppColors.white12,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 18),
                      Text(s.tasteLabel, style: AppType.label),
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: tasteOptions.map((taste) {
                          final selected = _shot.tastes.contains(taste);
                          return GestureDetector(
                            onTap: () => _toggleTaste(taste),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 170),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.amber.withValues(alpha: 0.14)
                                    : AppColors.white06,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.amber.withValues(alpha: 0.35)
                                      : AppColors.strokeSoft,
                                ),
                              ),
                              child: Text(
                                s.tasteName(taste),
                                style: AppType.caption.copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: selected
                                      ? AppColors.amberSoft
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      Text(s.notesLabel, style: AppType.label),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _note,
                        onChanged: _saveNote,
                        minLines: 2,
                        maxLines: 4,
                        style: AppType.body.copyWith(fontSize: 13),
                        cursorColor: AppColors.amber,
                        decoration: InputDecoration(
                          hintText: s.notesHint,
                          hintStyle: AppType.bodySoft.copyWith(
                            fontSize: 12.5,
                            color: AppColors.textMuted,
                          ),
                          filled: true,
                          fillColor: AppColors.white06,
                          contentPadding: const EdgeInsets.all(13),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: AppColors.strokeSoft),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: AppColors.amber.withValues(alpha: 0.35),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                GradientButton(
                  label: s.done,
                  icon: LucideIcons.check,
                  onPressed: () {
                    _flushNote();
                    Navigator.pop(context);
                  },
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    s.changesSaved,
                    style: AppType.caption.copyWith(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppType.label.copyWith(fontSize: 10)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: AppType.number.copyWith(fontSize: 26),
                ),
                TextSpan(
                  text: ' $unit',
                  style: AppType.caption.copyWith(
                    fontSize: 10,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroDivider extends StatelessWidget {
  const _HeroDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 32,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: AppColors.stroke,
    );
  }
}

class _AdviceCard extends StatelessWidget {
  const _AdviceCard({required this.diagnosis});

  final ShotDiagnosis diagnosis;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      radius: 20,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          diagnosis.color.withValues(alpha: 0.10),
          const Color(0x06FFFFFF),
        ],
      ),
      borderColor: diagnosis.color.withValues(alpha: 0.18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: diagnosis.color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              LucideIcons.sparkles,
              size: 17,
              color: diagnosis.color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.whatToAdjust,
                  style: AppType.body.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  s.diagnosisAdvice(diagnosis),
                  style: AppType.bodySoft.copyWith(fontSize: 12.5, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});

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
