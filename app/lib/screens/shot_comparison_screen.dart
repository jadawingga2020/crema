import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analysis/comparison_graph_data.dart';
import '../analysis/shot_comparison.dart';
import '../analysis/shot_comparison_report.dart';
import '../l10n/app_strings.dart';
import '../l10n/localization.dart';
import '../models/shot.dart';
import '../services/shot_repository.dart';
import '../theme/comparison_theme.dart';
import '../utils/format.dart';
import '../widgets/comparison/overlay_extraction_graph.dart';

/// V23 Shot Comparison: compare two real saved shots side by side.
///
/// All values, notes, tags, timestamps and graph samples come from the user's
/// shot history. Missing data is shown as `—` / "Not recorded" and legacy shots
/// stay readable; nothing is generated or interpolated.
class ShotComparisonScreen extends StatefulWidget {
  const ShotComparisonScreen({
    super.key,
    this.initialShotAId,
    this.initialShotBId,
  });

  /// Optional initial selections (used by tests and deep links). Invalid or
  /// duplicate ids fall back to the saved history order.
  final String? initialShotAId;
  final String? initialShotBId;

  @override
  State<ShotComparisonScreen> createState() => _ShotComparisonScreenState();
}

class _ShotComparisonScreenState extends State<ShotComparisonScreen> {
  String? _aId;
  String? _bId;
  bool _selectionInitialized = false;
  bool _savingFavorite = false;
  SharedPreferences? _prefs;
  final TextEditingController _noteController = TextEditingController();
  String? _notePairKey;

  @override
  void initState() {
    super.initState();
    _initPrefs();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _initPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    _prefs = prefs;
    _syncNoteForCurrentPair();
  }

  static String _pairKey(String idA, String idB) {
    final ids = [idA, idB]..sort();
    return 'crema.comparison.note.${ids[0]}__${ids[1]}';
  }

  void _syncNoteForCurrentPair() {
    final a = _aId;
    final b = _bId;
    if (a == null || b == null || a == b) return;
    final key = _pairKey(a, b);
    if (_notePairKey == key) return;
    _notePairKey = key;
    final saved = _prefs?.getString(key) ?? '';
    if (_noteController.text != saved) {
      _noteController.text = saved;
    }
  }

  void _saveComparisonNote(String value) {
    final key = _notePairKey;
    if (key == null) return;
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _prefs?.remove(key);
    } else {
      _prefs?.setString(key, value);
    }
  }

  void _swapShots(Shot a, Shot b) {
    setState(() {
      _aId = b.id;
      _bId = a.id;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_selectionInitialized) return;
    _selectionInitialized = true;
    final shots = context.read<ShotRepository>().shots;
    final pair = resolveComparisonPair(
      shots,
      aId: widget.initialShotAId,
      bId: widget.initialShotBId,
    );
    _aId = pair.a?.id;
    _bId = pair.b?.id;
  }

  Future<void> _pickShot(
    bool forA, {
    required String? currentId,
    required String? otherId,
  }) async {
    final repo = context.read<ShotRepository>();
    final shots = repo.shots;
    if (shots.length < 2) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _ShotPickerSheet(
        shots: shots,
        forA: forA,
        currentId: currentId,
        otherId: otherId,
      ),
    );
    if (!mounted || picked == null) return;
    if (picked == otherId) {
      // Defensive guard: the opposing row is disabled in the sheet, but never
      // allow the same shot to be selected for both sides.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.comparisonDifferentShots)),
      );
      return;
    }
    setState(() {
      if (forA) {
        _aId = picked;
      } else {
        _bId = picked;
      }
    });
  }

  Future<void> _setFavorite(bool forA, Shot a, Shot b) async {
    if (_savingFavorite) return;
    _savingFavorite = true;
    final repo = context.read<ShotRepository>();
    final target = forA ? a : b;
    final other = forA ? b : a;
    final alreadyThisFavorite = target.favorite && !other.favorite;
    final nextFavorite = !alreadyThisFavorite;
    try {
      if (!nextFavorite) {
        await repo.update(target.copyWith(favorite: false));
      } else {
        if (other.favorite) {
          await repo.update(other.copyWith(favorite: false));
        }
        await repo.update(target.copyWith(favorite: true));
      }
      if (!mounted) return;
      final s = context.strings;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextFavorite
                ? s.comparisonFavoriteSaved(forA)
                : s.comparisonFavoriteRemoved(forA),
          ),
        ),
      );
    } finally {
      _savingFavorite = false;
    }
  }

  Future<void> _exportReport(Shot a, Shot b) async {
    final s = context.strings;
    ComparisonChoice? favorite;
    if (a.favorite && !b.favorite) {
      favorite = ComparisonChoice.a;
    } else if (b.favorite && !a.favorite) {
      favorite = ComparisonChoice.b;
    }
    try {
      ComparisonGraphData? graph;
      try {
        graph = ComparisonGraphData.fromShots(a, b);
      } catch (_) {
        graph = null;
      }
      final report = buildShotComparisonReport(
        shotA: a,
        shotB: b,
        favorite: favorite,
        graph: graph,
        comparisonNote: _noteController.text.trim(),
      );
      await Clipboard.setData(ClipboardData(text: report));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.comparisonReportCopied)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.comparisonExportFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final repo = context.watch<ShotRepository>();
    final shots = repo.shots;
    final pair = resolveComparisonPair(shots, aId: _aId, bId: _bId);
    final a = pair.a;
    final b = pair.b;
    final hasPair = a != null && b != null;
    if (hasPair) {
      _aId = a.id;
      _bId = b.id;
      _syncNoteForCurrentPair();
    }
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth < 380 ? 14.0 : 20.0;

    return Scaffold(
      backgroundColor: ComparisonColors.bg,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                12,
                horizontalPadding,
                28 + bottomInset,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ComparisonTopBar(
                    onExport: hasPair ? () => _exportReport(a, b) : null,
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: InkWell(
                      key: const ValueKey('comparison-back'),
                      onTap: () => Navigator.of(context).maybePop(),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 6,
                        ),
                        child: Text(
                          s.comparisonBackHistory,
                          style: ComparisonType.caption.copyWith(
                            color: ComparisonColors.soft,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    s.comparisonKicker,
                    style: ComparisonType.label.copyWith(
                      color: ComparisonColors.amber,
                      fontSize: 9.5,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.comparisonTitle,
                    style: ComparisonType.heroTitle.copyWith(
                      fontSize: screenWidth < 360 ? 28 : 34,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Text(
                      s.comparisonIntro,
                      style: ComparisonType.body.copyWith(
                        color: ComparisonColors.muted,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (!hasPair) ...[
                    _ComparisonPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PanelHeading(title: s.comparisonSectionSelect),
                          const SizedBox(height: 12),
                          _EmptyComparison(
                            onBack: Navigator.of(context).canPop()
                                ? () => Navigator.of(context).maybePop()
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    _ComparisonPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PanelHeading(
                            title: s.comparisonSectionSelect,
                            hint: s.comparisonSelectHint,
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _ActionButton(
                              key: const ValueKey('comparison-swap-button'),
                              label: s.comparisonSwapShots,
                              icon: LucideIcons.arrowLeftRight,
                              onTap: () => _swapShots(a, b),
                            ),
                          ),
                          const SizedBox(height: 12),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final cardA = _ShotCard(
                                shot: a,
                                isA: true,
                                onTap: () => _pickShot(
                                  true,
                                  currentId: a.id,
                                  otherId: b.id,
                                ),
                              );
                              final cardB = _ShotCard(
                                shot: b,
                                isA: false,
                                onTap: () => _pickShot(
                                  false,
                                  currentId: b.id,
                                  otherId: a.id,
                                ),
                              );
                              if (constraints.maxWidth >= 600) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: cardA),
                                    const SizedBox(width: 12),
                                    Expanded(child: cardB),
                                  ],
                                );
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  cardA,
                                  const SizedBox(height: 10),
                                  cardB,
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ComparisonPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PanelHeading(
                            title: s.comparisonSectionMetrics,
                            hint: s.comparisonMetricsHint,
                          ),
                          const SizedBox(height: 10),
                          _MetricsTable(
                            metrics: ShotComparisonMetrics.fromShots(a, b),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ComparisonPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PanelHeading(title: s.comparisonSectionGraph),
                          const SizedBox(height: 10),
                          _buildGraphSection(a, b, s),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ComparisonPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PanelHeading(
                            title: s.comparisonSectionTasting,
                            hint: s.comparisonTastingHint,
                          ),
                          const SizedBox(height: 12),
                          _TastingNotes(shotA: a, shotB: b),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ComparisonPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PanelHeading(title: s.comparisonSectionConclusion),
                          const SizedBox(height: 8),
                          Text(
                            s.comparisonConclusionBody,
                            style: ComparisonType.caption.copyWith(
                              color: ComparisonColors.muted,
                              fontSize: 11.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _KeyDifferencesSummary(
                            metrics: ShotComparisonMetrics.fromShots(a, b),
                          ),
                          const SizedBox(height: 12),
                          _FavoriteChoices(
                            shotA: a,
                            shotB: b,
                            onSelected: (forA) => _setFavorite(forA, a, b),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            s.comparisonNoteLabel,
                            style: ComparisonType.label.copyWith(
                              color: ComparisonColors.muted,
                              fontSize: 9.5,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 7),
                          TextField(
                            key: const ValueKey('comparison-note-input'),
                            controller: _noteController,
                            onChanged: _saveComparisonNote,
                            minLines: 2,
                            maxLines: 4,
                            style: ComparisonType.body.copyWith(fontSize: 13),
                            cursorColor: ComparisonColors.amber,
                            decoration: InputDecoration(
                              hintText: s.comparisonNoteHint,
                              hintStyle: ComparisonType.caption.copyWith(
                                fontSize: 12,
                                color: ComparisonColors.muted,
                              ),
                              filled: true,
                              fillColor: ComparisonColors.panel2,
                              contentPadding: const EdgeInsets.all(12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                                borderSide: const BorderSide(
                                  color: ComparisonColors.line,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                                borderSide: const BorderSide(
                                  color: ComparisonColors.line,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                                borderSide: const BorderSide(
                                  color: ComparisonColors.amber,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ComparisonPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PanelHeading(title: s.comparisonSectionExport),
                          const SizedBox(height: 7),
                          Text(
                            s.comparisonExportHint,
                            style: ComparisonType.caption.copyWith(
                              fontSize: 11.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _ActionButton(
                            key: const ValueKey('comparison-export-bottom'),
                            label: s.comparisonExport,
                            icon: LucideIcons.copy,
                            primary: true,
                            expand: true,
                            onTap: () => _exportReport(a, b),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Center(
                    child: Text(
                      s.comparisonFooter,
                      textAlign: TextAlign.center,
                      style: ComparisonType.label.copyWith(
                        color: ComparisonColors.muted,
                        fontSize: 8.5,
                        letterSpacing: 1.2,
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

  Widget _buildGraphSection(Shot a, Shot b, AppStrings s) {
    try {
      final data = ComparisonGraphData.fromShots(a, b);
      return OverlayExtractionGraph(data: data);
    } catch (_) {
      return Container(
        key: const ValueKey('comparison-graph-error'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ComparisonColors.panel2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ComparisonColors.pillActiveBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              LucideIcons.triangleAlert,
              size: 16,
              color: ComparisonColors.amber,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.comparisonErrorTitle, style: ComparisonType.cardTitle),
                  const SizedBox(height: 4),
                  Text(s.comparisonErrorBody, style: ComparisonType.caption),
                ],
              ),
            ),
          ],
        ),
      );
    }
  }
}

class _ComparisonTopBar extends StatelessWidget {
  const _ComparisonTopBar({required this.onExport});

  final VoidCallback? onExport;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final brand = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 9,
      runSpacing: 6,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ComparisonColors.amber, width: 1.5),
          ),
          child: Center(
            child: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: ComparisonColors.amber,
              ),
            ),
          ),
        ),
        RichText(
          text: TextSpan(
            style: ComparisonType.number.copyWith(
              fontSize: 22,
              letterSpacing: -1.1,
            ),
            children: const [
              TextSpan(text: 'crema'),
              TextSpan(
                text: '.',
                style: TextStyle(color: ComparisonColors.amber),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: ComparisonColors.panel2,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: ComparisonColors.controlBorder),
          ),
          child: Text(
            s.comparisonVersion,
            style: ComparisonType.label.copyWith(
              color: ComparisonColors.muted,
              fontSize: 8.5,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        brand,
        if (onExport != null)
          _ActionButton(
            key: const ValueKey('comparison-export-top'),
            label: s.comparisonExportReport,
            icon: LucideIcons.share,
            onTap: onExport,
          ),
      ],
    );
  }
}

class _ComparisonPanel extends StatelessWidget {
  const _ComparisonPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: ComparisonColors.panel,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: ComparisonColors.line),
      ),
      child: child,
    );
  }
}

class _PanelHeading extends StatelessWidget {
  const _PanelHeading({required this.title, this.hint});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 4,
      children: [
        Text(
          title.toUpperCase(),
          style: ComparisonType.label.copyWith(
            color: ComparisonColors.muted,
            fontSize: 9.5,
            letterSpacing: 1.2,
          ),
        ),
        if (hint != null)
          Text(
            hint!,
            style: ComparisonType.caption.copyWith(
              fontSize: 10.5,
              color: ComparisonColors.muted,
            ),
          ),
      ],
    );
  }
}

class _EmptyComparison extends StatelessWidget {
  const _EmptyComparison({this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Container(
      key: const ValueKey('comparison-empty'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: ComparisonColors.panel2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ComparisonColors.chartBorder),
      ),
      child: Column(
        children: [
          const Icon(
            LucideIcons.arrowRightLeft,
            size: 26,
            color: ComparisonColors.muted,
          ),
          const SizedBox(height: 10),
          Text(
            s.comparisonNeedTwoTitle,
            textAlign: TextAlign.center,
            style: ComparisonType.sectionTitle,
          ),
          const SizedBox(height: 6),
          Text(
            s.comparisonNeedTwoBody,
            textAlign: TextAlign.center,
            style: ComparisonType.caption.copyWith(fontSize: 12),
          ),
          if (onBack != null) ...[
            const SizedBox(height: 14),
            _ActionButton(
              label: s.comparisonBackHistory,
              icon: LucideIcons.arrowLeft,
              onTap: onBack,
            ),
          ],
        ],
      ),
    );
  }
}

class _ShotCard extends StatelessWidget {
  const _ShotCard({
    required this.shot,
    required this.isA,
    required this.onTap,
  });

  final Shot shot;
  final bool isA;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final accent = isA ? ComparisonColors.amber : ComparisonColors.blue;
    final dose = _positive(shot.dose);
    final yieldGrams = _positive(shot.yieldGrams);
    final ratio = dose != null && yieldGrams != null
        ? '1:${(yieldGrams / dose).toStringAsFixed(2)}'
        : '—';
    final time = _positive(shot.totalDuration);
    final scaleLabel = shot.demo
        ? s.comparisonDemoShot
        : (shot.scaleName != null && shot.scaleName!.trim().isNotEmpty
            ? shot.scaleName!.trim()
            : s.comparisonScaleFallback);
    final role = isA ? s.comparisonShotAReference : s.comparisonShotBCompare;
    final selector = isA ? s.comparisonSelectA : s.comparisonSelectB;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('comparison-shot-${isA ? 'a' : 'b'}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: ComparisonColors.panel2,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.55)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 23,
                    height: 23,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: accent.withValues(alpha: 0.45)),
                    ),
                    child: Center(
                      child: Text(
                        isA ? 'A' : 'B',
                        style: ComparisonType.number.copyWith(
                          color: accent,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      role,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ComparisonType.label.copyWith(
                        color: accent,
                        fontSize: 9,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  if (shot.favorite) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      LucideIcons.star,
                      size: 14,
                      color: ComparisonColors.amber,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 9),
              Text(
                formatShotDate(shot.date, language: s.language),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ComparisonType.cardTitle,
              ),
              const SizedBox(height: 5),
              Wrap(
                spacing: 8,
                runSpacing: 3,
                children: [
                  Text(
                    '${dose == null ? '—' : '${dose.toStringAsFixed(1)} g'} → '
                    '${yieldGrams == null ? '—' : '${yieldGrams.toStringAsFixed(1)} g'}',
                    style: ComparisonType.caption.copyWith(
                      color: ComparisonColors.soft,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    ratio,
                    style: ComparisonType.caption.copyWith(
                      color: ComparisonColors.soft,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    time == null ? '—' : '${time.toStringAsFixed(1)} s',
                    style: ComparisonType.caption.copyWith(
                      color: ComparisonColors.soft,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  const Icon(
                    LucideIcons.coffee,
                    size: 12,
                    color: ComparisonColors.muted,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      scaleLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ComparisonType.caption.copyWith(
                        fontSize: 10.5,
                        color: ComparisonColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      selector,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ComparisonType.caption.copyWith(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    LucideIcons.arrowRightLeft,
                    size: 13,
                    color: ComparisonColors.muted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricsTable extends StatelessWidget {
  const _MetricsTable({required this.metrics});

  final ShotComparisonMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final rows = <(String, ComparisonMetric)>[
      (s.comparisonMetricDose, metrics.dose),
      (s.comparisonMetricYield, metrics.yieldGrams),
      (s.comparisonMetricRatio, metrics.ratio),
      (s.comparisonMetricPreInfusion, metrics.preInfusion),
      (s.comparisonMetricTotalTime, metrics.totalTime),
      (s.comparisonMetricExtractionTime, metrics.extractionTime),
      (s.comparisonMetricAverageFlow, metrics.averageFlow),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 310) {
          return _compactTable(s, rows);
        }
        return _wideTable(s, rows);
      },
    );
  }

  Widget _wideTable(
    AppStrings s,
    List<(String, ComparisonMetric)> rows,
  ) {
    final headerStyle = ComparisonType.label.copyWith(
      fontSize: 8.5,
      letterSpacing: 0.8,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            children: [
              Expanded(
                flex: 16,
                child: Text(s.comparisonMetricHeader, style: headerStyle),
              ),
              Expanded(
                flex: 10,
                child: Text(
                  s.comparisonShotAHeader,
                  textAlign: TextAlign.right,
                  style: headerStyle.copyWith(color: ComparisonColors.amber),
                ),
              ),
              Expanded(
                flex: 10,
                child: Text(
                  s.comparisonShotBHeader,
                  textAlign: TextAlign.right,
                  style: headerStyle.copyWith(color: ComparisonColors.blue),
                ),
              ),
              Expanded(
                flex: 10,
                child: Text(
                  s.comparisonDifferenceHeader,
                  textAlign: TextAlign.right,
                  style: headerStyle,
                ),
              ),
            ],
          ),
        ),
        Container(height: 1, color: ComparisonColors.line),
        for (final row in rows)
          _MetricWideRow(
            key: ValueKey('comparison-row-${row.$2.kind.name}'),
            label: row.$1,
            metric: row.$2,
          ),
      ],
    );
  }

  Widget _compactTable(
    AppStrings s,
    List<(String, ComparisonMetric)> rows,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows)
          Container(
            key: ValueKey('comparison-row-${row.$2.kind.name}'),
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ComparisonColors.line, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  row.$1,
                  style: ComparisonType.cardTitle.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Expanded(
                      child: _CompactCell(
                        label: s.comparisonShotAHeader,
                        value: formatComparisonValue(
                          row.$2.kind,
                          row.$2.a,
                        ),
                        valueKey: ValueKey(
                          'comparison-${row.$2.kind.name}-a',
                        ),
                        labelColor: ComparisonColors.amber,
                        valueColor: row.$2.a == null
                            ? ComparisonColors.muted
                            : ComparisonColors.amber,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _CompactCell(
                        label: s.comparisonShotBHeader,
                        value: formatComparisonValue(
                          row.$2.kind,
                          row.$2.b,
                        ),
                        valueKey: ValueKey(
                          'comparison-${row.$2.kind.name}-b',
                        ),
                        labelColor: ComparisonColors.blue,
                        valueColor: row.$2.b == null
                            ? ComparisonColors.muted
                            : ComparisonColors.blue,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: _CompactCell(
                        label: s.comparisonDifferenceHeader,
                        value: formatComparisonDifference(
                          row.$2.kind,
                          row.$2.difference,
                        ),
                        valueKey: ValueKey(
                          'comparison-${row.$2.kind.name}-diff',
                        ),
                        labelColor: ComparisonColors.muted,
                        valueColor: row.$2.difference == null
                            ? ComparisonColors.muted
                            : ComparisonColors.text,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CompactCell extends StatelessWidget {
  const _CompactCell({
    required this.label,
    required this.value,
    required this.valueKey,
    required this.labelColor,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Key valueKey;
  final Color labelColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ComparisonType.label.copyWith(
            fontSize: 7.5,
            letterSpacing: 0.5,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            key: valueKey,
            style: ComparisonType.number.copyWith(
              fontSize: 12,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricWideRow extends StatelessWidget {
  const _MetricWideRow({
    super.key,
    required this.label,
    required this.metric,
  });

  final String label;
  final ComparisonMetric metric;

  @override
  Widget build(BuildContext context) {
    final aValue = formatComparisonValue(metric.kind, metric.a);
    final bValue = formatComparisonValue(metric.kind, metric.b);
    final diffValue = formatComparisonDifference(metric.kind, metric.difference);
    Widget cell(String text, Key key, Color color) {
      return Expanded(
        flex: 10,
        child: Align(
          alignment: Alignment.centerRight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              text,
              key: key,
              style: ComparisonType.number.copyWith(
                fontSize: 12.5,
                color: color,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: ComparisonColors.line, width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 16,
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ComparisonType.body.copyWith(fontSize: 12.5),
            ),
          ),
          cell(
            aValue,
            ValueKey('comparison-${metric.kind.name}-a'),
            metric.a == null ? ComparisonColors.muted : ComparisonColors.amber,
          ),
          cell(
            bValue,
            ValueKey('comparison-${metric.kind.name}-b'),
            metric.b == null ? ComparisonColors.muted : ComparisonColors.blue,
          ),
          cell(
            diffValue,
            ValueKey('comparison-${metric.kind.name}-diff'),
            metric.difference == null
                ? ComparisonColors.muted
                : ComparisonColors.text,
          ),
        ],
      ),
    );
  }
}

class _TastingNotes extends StatelessWidget {
  const _TastingNotes({required this.shotA, required this.shotB});

  final Shot shotA;
  final Shot shotB;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final a = _NoteCard(shot: shotA, isA: true);
        final b = _NoteCard(shot: shotB, isA: false);
        if (constraints.maxWidth >= 560) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: a),
              const SizedBox(width: 12),
              Expanded(child: b),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [a, const SizedBox(height: 10), b],
        );
      },
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.shot, required this.isA});

  final Shot shot;
  final bool isA;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final accent = isA ? ComparisonColors.amber : ComparisonColors.blue;
    final note = shot.note.trim();
    final label = isA ? s.comparisonShotAReference : s.comparisonShotBCompare;

    return Container(
      key: ValueKey('comparison-notes-${isA ? 'a' : 'b'}'),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: ComparisonColors.panel2,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ComparisonColors.inputLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ComparisonType.label.copyWith(
                    color: accent,
                    fontSize: 9,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            note.isEmpty ? s.comparisonNoNote : note,
            style: note.isEmpty
                ? ComparisonType.caption.copyWith(
                    color: ComparisonColors.muted,
                    fontStyle: FontStyle.italic,
                  )
                : ComparisonType.body.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 10),
          if (shot.tastes.isEmpty)
            Text(
              s.comparisonNoTags,
              style: ComparisonType.caption.copyWith(
                color: ComparisonColors.muted,
                fontStyle: FontStyle.italic,
                fontSize: 11,
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in shot.tastes)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: ComparisonColors.tagBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: ComparisonColors.pillActiveBorder
                            .withValues(alpha: 0.7),
                      ),
                    ),
                    child: Text(
                      s.tasteName(tag),
                      style: ComparisonType.caption.copyWith(
                        color: ComparisonColors.tagText,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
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

class _KeyDifferencesSummary extends StatelessWidget {
  const _KeyDifferencesSummary({required this.metrics});

  final ShotComparisonMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final items = <(String, ComparisonMetric)>[
      (s.comparisonMetricDose, metrics.dose),
      (s.comparisonMetricYield, metrics.yieldGrams),
      (s.comparisonMetricRatio, metrics.ratio),
      (s.comparisonMetricPreInfusion, metrics.preInfusion),
      (s.comparisonMetricTotalTime, metrics.totalTime),
      (s.comparisonMetricAverageFlow, metrics.averageFlow),
    ];

    return Container(
      key: const ValueKey('comparison-diff-summary'),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: ComparisonColors.panel2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ComparisonColors.inputLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.comparisonKeyDifferences,
            style: ComparisonType.label.copyWith(
              fontSize: 8.5,
              color: ComparisonColors.muted,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              for (final item in items)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: ComparisonColors.chartBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ComparisonColors.chartBorder),
                  ),
                  child: Text(
                    '${item.$1}: ${formatComparisonDifference(item.$2.kind, item.$2.difference)}',
                    style: ComparisonType.caption.copyWith(
                      fontSize: 10.5,
                      color: item.$2.difference == null
                          ? ComparisonColors.muted
                          : ComparisonColors.soft,
                      fontFeatures: const [FontFeature.tabularFigures()],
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

class _FavoriteChoices extends StatelessWidget {
  const _FavoriteChoices({
    required this.shotA,
    required this.shotB,
    required this.onSelected,
  });

  final Shot shotA;
  final Shot shotB;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return LayoutBuilder(
      builder: (context, constraints) {
        final a = _FavoriteChoice(
          key: const ValueKey('comparison-favorite-a'),
          text: shotA.favorite
              ? s.comparisonFavoriteSelected(true)
              : s.comparisonMarkFavorite(true),
          accent: ComparisonColors.amber,
          selected: shotA.favorite,
          onTap: () => onSelected(true),
        );
        final b = _FavoriteChoice(
          key: const ValueKey('comparison-favorite-b'),
          text: shotB.favorite
              ? s.comparisonFavoriteSelected(false)
              : s.comparisonMarkFavorite(false),
          accent: ComparisonColors.blue,
          selected: shotB.favorite,
          onTap: () => onSelected(false),
        );
        if (constraints.maxWidth >= 480) {
          return Row(
            children: [
              Expanded(child: a),
              const SizedBox(width: 10),
              Expanded(child: b),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [a, const SizedBox(height: 8), b],
        );
      },
    );
  }
}

class _FavoriteChoice extends StatelessWidget {
  const _FavoriteChoice({
    super.key,
    required this.text,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.12)
                : ComparisonColors.panel2,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.75)
                  : ComparisonColors.inputLine,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                LucideIcons.star,
                size: 17,
                color: selected ? accent : ComparisonColors.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: ComparisonType.caption.copyWith(
                    color: selected ? ComparisonColors.text : ComparisonColors.soft,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
    this.expand = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final background =
        primary ? ComparisonColors.amber : ComparisonColors.controlBg;
    final foreground =
        primary ? const Color(0xFF1E160D) : ComparisonColors.text;
    final border =
        primary ? ComparisonColors.amber : ComparisonColors.controlBorder;

    final labelStyle = ComparisonType.caption.copyWith(
      color: foreground,
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
    );
    final children = <Widget>[
      Icon(icon, size: 15, color: foreground),
      const SizedBox(width: 7),
      if (expand)
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: labelStyle,
          ),
        )
      else
        Text(
          label,
          textAlign: TextAlign.center,
          style: labelStyle,
        ),
    ];

    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: children,
          ),
        ),
      ),
    );

    if (expand) {
      return SizedBox(
        width: double.infinity,
        child: Center(child: button),
      );
    }
    return button;
  }
}

class _ShotPickerSheet extends StatelessWidget {
  const _ShotPickerSheet({
    required this.shots,
    required this.forA,
    required this.currentId,
    required this.otherId,
  });

  final List<Shot> shots;
  final bool forA;
  final String? currentId;
  final String? otherId;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final accent = forA ? ComparisonColors.amber : ComparisonColors.blue;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: ComparisonColors.panel,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(
          top: BorderSide(color: ComparisonColors.line),
          left: BorderSide(color: ComparisonColors.line),
          right: BorderSide(color: ComparisonColors.line),
        ),
      ),
      padding: EdgeInsets.fromLTRB(14, 10, 14, 14 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: ComparisonColors.line,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  s.comparisonPickTitle(forA),
                  key: const ValueKey('comparison-picker-title'),
                  style: ComparisonType.sectionTitle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${shots.length}',
                style: ComparisonType.caption.copyWith(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: shots.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final shot = shots[index];
                final isOther = shot.id == otherId;
                final isCurrent = shot.id == currentId;
                return _PickerRow(
                  shot: shot,
                  isA: forA,
                  accent: accent,
                  isCurrent: isCurrent,
                  isOther: isOther,
                  onTap: isOther
                      ? null
                      : () => Navigator.of(context).pop(shot.id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.shot,
    required this.isA,
    required this.accent,
    required this.isCurrent,
    required this.isOther,
    required this.onTap,
  });

  final Shot shot;
  final bool isA;
  final Color accent;
  final bool isCurrent;
  final bool isOther;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final dose = _positive(shot.dose);
    final yieldGrams = _positive(shot.yieldGrams);
    final time = _positive(shot.totalDuration);
    final meta =
        '${dose == null ? '—' : '${dose.toStringAsFixed(1)} g'} → '
        '${yieldGrams == null ? '—' : '${yieldGrams.toStringAsFixed(1)} g'} · '
        '${time == null ? '—' : '${time.toStringAsFixed(1)} s'}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('comparison-pick-${shot.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Opacity(
          opacity: isOther ? 0.5 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            decoration: BoxDecoration(
              color: isCurrent
                  ? accent.withValues(alpha: 0.10)
                  : ComparisonColors.panel2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isCurrent
                    ? accent.withValues(alpha: 0.65)
                    : ComparisonColors.inputLine,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    isOther
                        ? LucideIcons.lock
                        : (isCurrent
                            ? LucideIcons.checkCircle
                            : LucideIcons.coffee),
                    size: 15,
                    color: isOther ? ComparisonColors.muted : accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatShotDate(shot.date, language: s.language),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ComparisonType.cardTitle.copyWith(
                          color: isOther
                              ? ComparisonColors.muted
                              : ComparisonColors.text,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ComparisonType.caption.copyWith(
                          fontSize: 10.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (isOther) ...[
                        const SizedBox(height: 3),
                        Text(
                          s.comparisonAlreadySelected(!isA),
                          key: ValueKey('comparison-pick-blocked-${shot.id}'),
                          style: ComparisonType.caption.copyWith(
                            fontSize: 10.5,
                            color: ComparisonColors.amber,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (isCurrent) ...[
                  const SizedBox(width: 8),
                  Icon(LucideIcons.check, size: 16, color: accent),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

double? _positive(double value) {
  if (!value.isFinite || value <= 0) return null;
  return value;
}
