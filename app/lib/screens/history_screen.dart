import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../analysis/extraction_analyzer.dart';
import '../l10n/app_strings.dart';
import '../l10n/localization.dart';
import '../models/extraction_profile.dart';
import '../models/shot.dart';
import '../services/shot_repository.dart';
import '../state/brew_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/diagnosis_badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/gradient_button.dart';
import '../widgets/sparkline.dart';
import 'result_screen.dart';
import 'shot_comparison_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, this.onGoBrew});

  final VoidCallback? onGoBrew;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

enum _HistoryFilter { all, real, demo, favorite, balanced, fast, slow }

class _HistoryScreenState extends State<HistoryScreen> {
  int _metric = 0;
  _HistoryFilter _filter = _HistoryFilter.all;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Shot> _filterShots(List<Shot> shots, AppStrings s) {
    final q = _query.trim().toLowerCase();
    return shots.where((shot) {
      switch (_filter) {
        case _HistoryFilter.all:
          break;
        case _HistoryFilter.real:
          if (shot.demo) return false;
        case _HistoryFilter.demo:
          if (!shot.demo) return false;
        case _HistoryFilter.favorite:
          if (!shot.favorite) return false;
        case _HistoryFilter.balanced:
          if (shot.diagnosis != ShotDiagnosis.balanced) return false;
        case _HistoryFilter.fast:
          if (shot.diagnosis != ShotDiagnosis.fast) return false;
        case _HistoryFilter.slow:
          if (shot.diagnosis != ShotDiagnosis.slow) return false;
      }
      if (q.isEmpty) return true;
      final noteMatch = shot.note.toLowerCase().contains(q);
      final tasteMatch = shot.tastes.any(
        (t) => t.toLowerCase().contains(q) || s.tasteName(t).toLowerCase().contains(q),
      );
      final diagMatch = shot.diagnosis.name.toLowerCase().contains(q) ||
          s.diagnosisLabel(shot.diagnosis).toLowerCase().contains(q);
      return noteMatch || tasteMatch || diagMatch;
    }).toList();
  }

  Future<void> _deleteShot(BuildContext context, ShotRepository repo, Shot shot) async {
    final s = context.strings;
    await repo.delete(shot.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(s.historyShotDeleted),
          action: SnackBarAction(
            label: s.historyUndo,
            textColor: AppColors.amberSoft,
            onPressed: () => repo.restore(shot),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<ShotRepository>();
    final brew = context.watch<BrewController>();
    final shots = repo.shots;
    final s = context.strings;
    final filteredShots = _filterShots(shots, s);
    final canCompare = shots.length >= 2;
    final bottomPad = 110 + MediaQuery.paddingOf(context).bottom;

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s.historyTitle, style: AppType.h1.copyWith(fontSize: 34)),
                  const SizedBox(height: 4),
                  Text(
                    shots.isEmpty
                        ? s.historySubtitleEmpty
                        : s.historySubtitle(shots.length, _days(shots)),
                    style: AppType.bodySoft,
                  ),
                  const SizedBox(height: 12),
                  _CompareEntry(
                    enabled: canCompare,
                    onTap: canCompare
                        ? () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ShotComparisonScreen(),
                              ),
                            )
                        : null,
                  ),
                  const SizedBox(height: 18),
                  if (shots.isEmpty)
                    _EmptyHistory(onGoBrew: widget.onGoBrew)
                  else ...[
                    _StatsCard(shots: shots),
                    const SizedBox(height: 14),
                    _TrendCard(
                      shots: shots,
                      metric: _metric,
                      onMetric: (m) => setState(() => _metric = m),
                    ),
                    const SizedBox(height: 14),
                    _InsightsCard(
                      shots: shots,
                      profile: brew.profile,
                      flowWindowSeconds: brew.flowWindowSeconds,
                    ),
                    const SizedBox(height: 22),
                    SectionLabel(
                      s.recentShots,
                      trailing: Text(
                        filteredShots.length == shots.length
                            ? '${shots.length}'
                            : '${filteredShots.length} / ${shots.length}',
                        style: AppType.caption.copyWith(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _SearchField(
                      controller: _searchController,
                      query: _query,
                      onChanged: (v) => setState(() => _query = v),
                      onClear: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
                    const SizedBox(height: 9),
                    _FilterBar(
                      selected: _filter,
                      onSelected: (f) => setState(() => _filter = f),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          if (shots.isNotEmpty && filteredShots.isEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, bottomPad),
              sliver: SliverToBoxAdapter(
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 22,
                  ),
                  radius: 18,
                  child: Column(
                    children: [
                      const Icon(
                        LucideIcons.searchX,
                        size: 20,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        s.historyFilterEmpty,
                        style: AppType.bodySoft,
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _query = '';
                            _filter = _HistoryFilter.all;
                          });
                        },
                        child: Text(
                          s.historyClearFilter,
                          style: AppType.caption.copyWith(
                            color: AppColors.amberSoft,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (shots.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad),
              sliver: SliverList.builder(
                itemCount: filteredShots.length,
                itemBuilder: (context, index) {
                  final shot = filteredShots[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Dismissible(
                      key: ValueKey('history-shot-${shot.id}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                          color: AppColors.bad.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppColors.bad.withValues(alpha: 0.28),
                          ),
                        ),
                        child: const Icon(
                          LucideIcons.trash2,
                          size: 18,
                          color: AppColors.bad,
                        ),
                      ),
                      onDismissed: (_) => _deleteShot(context, repo, shot),
                      child: _ShotCard(
                        shot: shot,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ResultScreen(shot: shot),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            )
          else
            SliverToBoxAdapter(child: SizedBox(height: bottomPad)),
        ],
      ),
    );
  }

  int _days(List<Shot> shots) {
    if (shots.length < 2) return 1;
    final oldest = shots.last.date;
    return DateTime.now().difference(oldest).inDays + 1;
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return TextField(
      key: const ValueKey('history-search-input'),
      controller: controller,
      onChanged: onChanged,
      style: AppType.body.copyWith(fontSize: 13),
      cursorColor: AppColors.amber,
      decoration: InputDecoration(
        hintText: s.historySearchHint,
        hintStyle: AppType.caption.copyWith(
          fontSize: 12,
          color: AppColors.textMuted,
        ),
        prefixIcon: const Icon(
          LucideIcons.search,
          size: 16,
          color: AppColors.textMuted,
        ),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                onPressed: onClear,
                icon: const Icon(
                  LucideIcons.x,
                  size: 15,
                  color: AppColors.textMuted,
                ),
              ),
        isDense: true,
        filled: true,
        fillColor: AppColors.white06,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.strokeSoft),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.strokeSoft),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: AppColors.amber.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.selected, required this.onSelected});

  final _HistoryFilter selected;
  final ValueChanged<_HistoryFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final items = <(_HistoryFilter, String)>[
      (_HistoryFilter.all, s.historyFilterAll),
      (_HistoryFilter.real, s.historyFilterReal),
      (_HistoryFilter.demo, s.historyFilterDemo),
      (_HistoryFilter.favorite, s.historyFilterFavorite),
      (_HistoryFilter.balanced, s.diagnosisLabel(ShotDiagnosis.balanced)),
      (_HistoryFilter.fast, s.diagnosisLabel(ShotDiagnosis.fast)),
      (_HistoryFilter.slow, s.diagnosisLabel(ShotDiagnosis.slow)),
    ];

    return SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, i) {
          final item = items[i];
          final active = item.$1 == selected;
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => onSelected(item.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active
                      ? AppColors.amber.withValues(alpha: 0.16)
                      : AppColors.white06,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: active
                        ? AppColors.amber.withValues(alpha: 0.36)
                        : AppColors.strokeSoft,
                  ),
                ),
                child: Text(
                  item.$2,
                  style: AppType.caption.copyWith(
                    fontSize: 11,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active ? AppColors.amberSoft : AppColors.textMuted,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CompareEntry extends StatelessWidget {
  const _CompareEntry({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Opacity(
      opacity: enabled ? 1.0 : 0.55,
      child: GlassCard(
        key: const ValueKey('history-compare-button'),
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        radius: 18,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: enabled ? 0.12 : 0.06),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppColors.amber.withValues(alpha: enabled ? 0.22 : 0.10),
                ),
              ),
              child: Icon(
                LucideIcons.arrowRightLeft,
                size: 16,
                color: enabled ? AppColors.amber : AppColors.textMuted,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.comparisonTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    enabled ? s.comparisonSelectHint : s.comparisonNeedTwoHint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.shots});

  final List<Shot> shots;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final avgTime = shots.fold<double>(
            0, (sum, e) => sum + e.totalDuration) /
        math.max(1, shots.length);
    final avgRatio =
        shots.fold<double>(0, (sum, e) => sum + e.ratio) / math.max(1, shots.length);
    final balanced = shots
        .where((shot) => shot.diagnosis == ShotDiagnosis.balanced)
        .length;
    final pct = (balanced / math.max(1, shots.length) * 100).round();

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      radius: 20,
      child: Row(
        children: [
          Expanded(
            child: _Stat(label: s.statShots, value: '${shots.length}'),
          ),
          const _StatDivider(),
          Expanded(
            child: _Stat(
              label: s.statAvgTime,
              value: avgTime.toStringAsFixed(1),
              unit: 's',
            ),
          ),
          const _StatDivider(),
          Expanded(
            child: _Stat(
              label: s.statAvgRatio,
              value: formatBrewRatio(avgRatio),
            ),
          ),
          const _StatDivider(),
          Expanded(
            child: _Stat(
              label: s.statBalanced,
              value: '$pct',
              unit: '%',
              accent: AppColors.good,
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.unit,
    this.accent,
  });

  final String label;
  final String value;
  final String? unit;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.label.copyWith(fontSize: 9.5, letterSpacing: 0.7),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: AppType.number.copyWith(
                    fontSize: 19,
                    color: accent ?? AppColors.cream,
                  ),
                ),
                if (unit != null)
                  TextSpan(
                    text: ' $unit',
                    style: AppType.caption.copyWith(
                      fontSize: 9.5,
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

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: AppColors.strokeSoft,
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({
    required this.shots,
    required this.metric,
    required this.onMetric,
  });

  final List<Shot> shots;
  final int metric;
  final ValueChanged<int> onMetric;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final data = shots.take(9).toList().reversed.toList();
    final values = data.map((s) {
      if (metric == 0) return s.totalDuration;
      if (metric == 1) return s.ratio;
      return s.avgFlow;
    }).toList();
    final avg = values.isEmpty
        ? 0.0
        : values.fold<double>(0, (a, b) => a + b) / values.length;

    final summary = metric == 0
        ? s.trendAvgSeconds(avg)
        : metric == 1
            ? s.trendAvgRatio(avg)
            : s.trendAvgFlow(avg);

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(s.trend, style: AppType.h3),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: AppType.caption.copyWith(
                    fontSize: 11,
                    color: AppColors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _MetricSelector(metric: metric, onMetric: onMetric),
          const SizedBox(height: 14),
          SizedBox(
            height: 128,
            child: data.length < 2
                ? Center(
                    child: Text(
                      s.trendNeedMore,
                      style: AppType.caption.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  )
                : _TrendChart(values: values, avg: avg),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                formatShortDate(data.first.date, language: s.language),
                style: AppType.caption.copyWith(
                  fontSize: 9.5,
                  color: AppColors.textMuted,
                ),
              ),
              const Spacer(),
              Container(
                width: 14,
                height: 1,
                color: AppColors.amber.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 5),
              Text(
                s.averageLabel,
                style: AppType.caption.copyWith(
                  fontSize: 9,
                  color: AppColors.textMuted,
                ),
              ),
              const Spacer(),
              Text(
                formatShortDate(data.last.date, language: s.language),
                style: AppType.caption.copyWith(
                  fontSize: 9.5,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricSelector extends StatelessWidget {
  const _MetricSelector({required this.metric, required this.onMetric});

  final int metric;
  final ValueChanged<int> onMetric;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final labels = [s.metricTime, s.metricRatio, s.metricFlow];
    return Container(
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.white06,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppColors.strokeSoft),
      ),
      child: Row(
        children: List.generate(labels.length, (i) {
          final selected = i == metric;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onMetric(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.amber.withValues(alpha: 0.16)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  labels[i],
                  style: AppType.caption.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? AppColors.amberSoft
                        : AppColors.textMuted,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.values, required this.avg});

  final List<double> values;
  final double avg;

  @override
  Widget build(BuildContext context) {
    final maxV = values.reduce(math.max);
    final maxY = math.max(1.0, maxV * 1.25);
    final spots = List.generate(
      values.length,
      (i) => FlSpot(i.toDouble(), values[i]),
    );

    return LineChart(
      LineChartData(
        minX: -0.3,
        maxX: values.length - 0.7,
        minY: 0,
        maxY: maxY,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY / 2,
          getDrawingHorizontalLine: (v) => FlLine(
            color: AppColors.white06,
            strokeWidth: 1,
            dashArray: [2, 7],
          ),
        ),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            HorizontalLine(
              y: avg,
              color: AppColors.amber.withValues(alpha: 0.28),
              strokeWidth: 1,
              dashArray: [3, 5],
            ),
          ],
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.3,
            preventCurveOverShooting: true,
            barWidth: 2.2,
            isStrokeCapRound: true,
            gradient: const LinearGradient(
              colors: [Color(0xFFF7D196), Color(0xFFE9A24A)],
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x33E9A24A), Color(0x00E9A24A)],
              ),
            ),
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) =>
                  FlDotCirclePainter(
                radius: 2.6,
                color: AppColors.bgSoft,
                strokeWidth: 1.6,
                strokeColor: AppColors.amberSoft,
              ),
            ),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
    );
  }
}

class _ShotCard extends StatelessWidget {
  const _ShotCard({required this.shot, required this.onTap});

  final Shot shot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 11),
      radius: 18,
      onTap: onTap,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        formatShotDate(shot.date, language: s.language),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.caption.copyWith(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    if (shot.demo) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white06,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          s.demoShort,
                          style: AppType.label.copyWith(
                            fontSize: 9,
                            letterSpacing: 0.6,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              DiagnosisBadge(diagnosis: shot.diagnosis, compact: true),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: shot.dose.toStringAsFixed(1),
                          style: AppType.number.copyWith(
                            fontSize: 19,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        TextSpan(
                          text: '  →  ',
                          style: AppType.caption.copyWith(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        TextSpan(
                          text: shot.yieldGrams.toStringAsFixed(1),
                          style: AppType.number.copyWith(fontSize: 23),
                        ),
                        TextSpan(
                          text: ' g',
                          style: AppType.caption.copyWith(
                            fontSize: 10,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatSeconds(shot.totalDuration),
                style: AppType.mono.copyWith(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatBrewRatio(shot.ratio),
                style: AppType.mono.copyWith(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Sparkline(
            samples: shot.curve,
            height: 20,
            color: shot.diagnosis.color,
          ),
        ],
      ),
    );
  }
}

/// Aggregated professional metrics from saved shots. Averages include only
/// values that the measured weight/flow data supports; pressure stays an
/// explicit placeholder until a real pressure sensor supplies readings.
class _InsightsCard extends StatelessWidget {
  const _InsightsCard({
    required this.shots,
    required this.profile,
    required this.flowWindowSeconds,
  });

  final List<Shot> shots;
  final ExtractionProfile profile;
  final double flowWindowSeconds;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final peaks = <double>[];
    final preDurations = <double>[];
    final brewingDurations = <double>[];
    final pressures = <double>[];
    var onTarget = 0;
    var phaseCount = 0;

    for (final shot in shots) {
      final analysis = ExtractionAnalyzer.forShot(
        shot,
        profile: profile,
        flowWindowSeconds: flowWindowSeconds,
      );
      final metrics = analysis.metrics(dose: shot.dose);
      if (analysis.hasMotion && metrics.peakFlow != null) {
        peaks.add(metrics.peakFlow!);
      }
      if (metrics.preInfusionDuration != null) {
        preDurations.add(metrics.preInfusionDuration!);
      }
      if (metrics.brewingDuration != null) {
        brewingDurations.add(metrics.brewingDuration!);
      }
      if (metrics.pressure != null) pressures.add(metrics.pressure!);
      for (final phase in analysis.phases) {
        phaseCount++;
        if (phase.verdict == PhaseVerdict.onTarget) onTarget++;
      }
    }

    double? average(List<double> values) {
      if (values.isEmpty) return null;
      return values.fold<double>(0, (a, b) => a + b) / values.length;
    }

    final avgPeak = average(peaks);
    final avgPre = average(preDurations);
    final avgBrewing = average(brewingDurations);
    final targetPct =
        phaseCount == 0 ? null : (onTarget / phaseCount * 100).round();
    final avgPressure = average(pressures);

    return GlassCard(
      key: const ValueKey('history-insights'),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.extractionInsights,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.h3.copyWith(fontSize: 19),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                LucideIcons.flaskConical,
                size: 15,
                color: AppColors.amberSoft,
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            s.insightsSubtitle,
            style: AppType.caption.copyWith(
              fontSize: 10.5,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 8.0;
              final width = (constraints.maxWidth - spacing) / 2;
              Widget cell(String label, String value, String? unit) {
                return SizedBox(
                  width: width,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                    decoration: BoxDecoration(
                      color: AppColors.white06,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: AppColors.strokeSoft),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.label.copyWith(
                            fontSize: 9.5,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: value,
                                  style: AppType.mono.copyWith(
                                    fontSize: 15,
                                    color: value == s.unavailableValue
                                        ? AppColors.textMuted
                                        : AppColors.cream,
                                  ),
                                ),
                                if (unit != null)
                                  TextSpan(
                                    text: ' $unit',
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
                  ),
                );
              }

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  cell(
                    s.insightPeakFlow,
                    avgPeak == null
                        ? s.unavailableValue
                        : avgPeak.toStringAsFixed(2),
                    avgPeak == null ? null : 'g/s',
                  ),
                  cell(
                    s.insightPreInfusion,
                    avgPre == null
                        ? s.unavailableValue
                        : avgPre.toStringAsFixed(1),
                    avgPre == null ? null : 's',
                  ),
                  cell(
                    s.insightBrewing,
                    avgBrewing == null
                        ? s.unavailableValue
                        : avgBrewing.toStringAsFixed(1),
                    avgBrewing == null ? null : 's',
                  ),
                  cell(
                    s.insightPhaseTarget,
                    targetPct == null ? s.unavailableValue : '$targetPct',
                    targetPct == null ? null : '%',
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                avgPressure == null
                    ? Icons.sensors_off_rounded
                    : Icons.speed_rounded,
                size: 13,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                s.insightPressure,
                style: AppType.caption.copyWith(
                  fontSize: 10.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  avgPressure == null
                      ? '${s.unavailableValue} · ${s.pressureSensorMissing}'
                      : '${avgPressure.toStringAsFixed(1)} bar',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: AppType.caption.copyWith(
                    fontSize: 10.5,
                    color: avgPressure == null
                        ? AppColors.textMuted
                        : AppColors.cream,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({this.onGoBrew});

  final VoidCallback? onGoBrew;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      radius: 24,
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.amber.withValues(alpha: 0.10),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.amber.withValues(alpha: 0.18),
              ),
            ),
            child: const Icon(LucideIcons.coffee,
                color: AppColors.amber, size: 26),
          ),
          const SizedBox(height: 16),
          Text(s.noShotsTitle, style: AppType.h3),
          const SizedBox(height: 5),
          Text(
            s.noShotsBody,
            textAlign: TextAlign.center,
            style: AppType.bodySoft.copyWith(fontSize: 12.5),
          ),
          const SizedBox(height: 18),
          GradientButton(
            label: s.pullAShot,
            icon: LucideIcons.play,
            expand: false,
            height: 48,
            onPressed: onGoBrew,
          ),
        ],
      ),
    );
  }
}
