import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../analysis/tolerance_engine.dart';
import '../l10n/localization.dart';
import '../models/recipe_models.dart';
import '../services/ble/scale_controller.dart';
import '../services/voice_assistant.dart';
import '../state/recipe_weighing_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/connection_chip.dart';
import '../widgets/glass_card.dart';
import '../widgets/gradient_button.dart';
import '../widgets/recipe/recipe_widgets.dart';
import 'connect_sheet.dart';
import 'recipe_summary_screen.dart';

/// Full-screen, one-handed Live Weighing screen for CREMA Recipe Scale Mode.
///
/// Designed in CREMA's deep-black, charcoal, warm-white, and espresso-amber
/// aesthetic with the current ingredient weight as the dominant focal point.
class RecipeWeighingScreen extends StatefulWidget {
  const RecipeWeighingScreen({super.key});

  @override
  State<RecipeWeighingScreen> createState() => _RecipeWeighingScreenState();
}

class _RecipeWeighingScreenState extends State<RecipeWeighingScreen>
    with WidgetsBindingObserver {
  bool _submitting = false;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      final ctrl = context.read<RecipeWeighingController>();
      if (ctrl.phase == RecipeWeighPhase.weighing) {
        ctrl.togglePause();
      }
    }
  }

  Future<bool> _confirmExit() async {
    if (_dialogOpen) return false;
    final ctrl = context.read<RecipeWeighingController>();
    if (!ctrl.isActive) return true;
    _dialogOpen = true;
    try {
      final s = context.strings;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Text(s.weighExitTitle, style: AppType.h3),
          content: Text(s.weighExitBody, style: AppType.bodySoft),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                s.cancel,
                style: AppType.body.copyWith(color: AppColors.textSecondary),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                s.weighExitConfirm,
                style: AppType.body.copyWith(color: AppColors.bad),
              ),
            ),
          ],
        ),
      );
      if (confirmed == true) {
        ctrl.cancelSession();
        return true;
      }
      return false;
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _handleNext() async {
    if (_submitting) return;
    _submitting = true;
    try {
      final ctrl = context.read<RecipeWeighingController>();
      final session = await ctrl.confirmNext();
      if (session != null && mounted) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => RecipeSummaryScreen(session: session),
          ),
        );
        ctrl.clearCompleted();
      }
    } finally {
      _submitting = false;
    }
  }

  Future<void> _handleReweigh(RecipeWeighingController ctrl) async {
    final idx = ctrl.currentIndex;
    final recorded = ctrl.recordedAt(idx);
    if (recorded != null && !ctrl.isRevisingPreviousStep) {
      if (_dialogOpen) return;
      _dialogOpen = true;
      try {
        final s = context.strings;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: Text(s.weighConfirmReviseTitle, style: AppType.h3),
            content: Text(
              s.weighConfirmReviseBody(recorded.name, recorded.actualWeight),
              style: AppType.bodySoft,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(
                  s.cancel,
                  style: AppType.body.copyWith(color: AppColors.textSecondary),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  s.weighConfirmReviseButton,
                  style: AppType.body.copyWith(color: AppColors.amberSoft),
                ),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          ctrl.beginReviseStep(idx);
        }
      } finally {
        _dialogOpen = false;
      }
      return;
    }
    ctrl.reweighCurrent();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<RecipeWeighingController>();
    final scale = context.watch<ScaleController>();
    final voice = context.watch<VoiceAssistant?>();
    final s = context.strings;
    final recipe = ctrl.activeRecipe;
    final ingredient = ctrl.currentIngredient;
    final bottom = MediaQuery.paddingOf(context).bottom;

    if (recipe == null || ingredient == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: AppBackground(
          child: Center(
            child: GhostButton(
              label: s.weighBack,
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
      );
    }

    final eval = ctrl.currentEvaluation;
    final recordedHere = ctrl.recordedAt(ctrl.currentIndex);
    final inspectingRecorded =
        recordedHere != null && !ctrl.isRevisingPreviousStep;
    final voiceActive =
        voice != null && voice.enabled && voice.recipeAlertsEnabled;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final allow = await _confirmExit();
        if (allow && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: AppBackground(
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Top Header Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: Row(
                    children: [
                      RecipeIconButton(
                        key: const ValueKey('weigh-exit-btn'),
                        icon: LucideIcons.x,
                        onTap: () async {
                          final allow = await _confirmExit();
                          if (allow && context.mounted) {
                            Navigator.pop(context);
                          }
                        },
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              recipe.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.body.copyWith(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              '${ctrl.currentIndex + 1} / ${ctrl.totalSteps}'
                              '${ctrl.isDemoSession ? ' · ${s.weighDemoBadge}' : ''}',
                              style: AppType.caption.copyWith(
                                fontSize: 11,
                                color: ctrl.isDemoSession
                                    ? AppColors.amberSoft
                                    : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      ConnectionChip(
                        status: scale.status,
                        name: scale.deviceName,
                        onTap: () => showConnectSheet(context),
                      ),
                    ],
                  ),
                ),

                // Main Scrollable Body
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Overall progress + voice status row
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: ctrl.overallProgress,
                                  minHeight: 5,
                                  backgroundColor: AppColors.white12,
                                  valueColor: const AlwaysStoppedAnimation(
                                    AppColors.amber,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            _VoiceStatusChip(
                              active: voiceActive,
                              onTap: voice == null
                                  ? null
                                  : () {
                                      if (!voice.enabled) {
                                        voice.setEnabled(true);
                                        voice.setRecipeAlertsEnabled(true);
                                      } else {
                                        voice.setRecipeAlertsEnabled(
                                          !voice.recipeAlertsEnabled,
                                        );
                                      }
                                    },
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Horizontal step progress strip
                        _ProgressStrip(ctrl: ctrl),
                        if (recipe.hasCoffeeSpec) ...[
                          const SizedBox(height: 10),
                          CoffeeSpecBanner(
                            coffeeDoseGrams: recipe.coffeeDoseGrams,
                            espressoYieldGrams: recipe.espressoYieldGrams,
                          ),
                        ],
                        const SizedBox(height: 14),

                        if (ctrl.phase == RecipeWeighPhase.awaitingTare)
                          _TarePromptCard(
                            scaleGrams: ctrl.currentCumulativeWeight,
                            isDemo: ctrl.isDemoSession,
                            onTare: ctrl.tareAndStart,
                          )
                        else ...[
                          // Ingredient Header + Status
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (ctrl.isRevisingPreviousStep)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 4),
                                        child: Text(
                                          s.weighRevisingBadge,
                                          style: AppType.label.copyWith(
                                            fontSize: 9.5,
                                            color: AppColors.amberSoft,
                                          ),
                                        ),
                                      ),
                                    Text(
                                      ingredient.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppType.h2.copyWith(fontSize: 24),
                                    ),
                                  ],
                                ),
                              ),
                              if (eval != null) ...[
                                const SizedBox(width: 8),
                                ToleranceStatusBadge(
                                  status: inspectingRecorded
                                      ? recordedHere.status
                                      : eval.status,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 12),

                          // HERO WEIGHT CARD
                          _HeroWeightCard(
                            weight: inspectingRecorded
                                ? recordedHere.actualWeight
                                : ctrl.currentIngredientWeight,
                            cumulative: ctrl.currentCumulativeWeight,
                            reference: ctrl.previousReference,
                            isStable: ctrl.isStable,
                            isPaused: ctrl.isPaused,
                            isDisconnected: ctrl.isDisconnected,
                            isStale: ctrl.isStale,
                            eval: eval,
                            recorded: inspectingRecorded ? recordedHere : null,
                          ),
                          const SizedBox(height: 12),

                          // Reliability / Alert Banner
                          if (ctrl.reliability != WeightReliability.reliable &&
                              !inspectingRecorded) ...[
                            _ReliabilityBanner(reliability: ctrl.reliability),
                            const SizedBox(height: 12),
                          ],

                          // Target / Tolerance Detail Grid
                          if (eval != null)
                            GlassCard(
                              padding: const EdgeInsets.all(14),
                              radius: 18,
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _DetailCell(
                                          label: s.weighTargetLabel,
                                          value: formatRecipeGrams(
                                            eval.targetWeight,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: _DetailCell(
                                          label: s.weighBelowLabel,
                                          value:
                                              '−${formatRecipeGrams(eval.allowedBelow)}',
                                        ),
                                      ),
                                      Expanded(
                                        child: _DetailCell(
                                          label: s.weighAboveLabel,
                                          value:
                                              '+${formatRecipeGrams(eval.allowedAbove)}',
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  const ThinDivider(),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _DetailCell(
                                          label: s.weighMinLabel,
                                          value: formatRecipeGrams(
                                            eval.minimumAllowed,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: _DetailCell(
                                          label: s.weighMaxLabel,
                                          value: formatRecipeGrams(
                                            eval.maximumAllowed,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: _DetailCell(
                                          label: s.weighDiffLabel,
                                          value: formatSignedGrams(
                                            inspectingRecorded
                                                ? recordedHere.difference
                                                : eval.difference,
                                          ),
                                          valueColor: toleranceStatusColor(
                                            inspectingRecorded
                                                ? recordedHere.status
                                                : eval.status,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                          if (ctrl.isDemoSession && !inspectingRecorded) ...[
                            const SizedBox(height: 12),
                            _DemoScaleStrip(
                              ctrl: ctrl,
                              target: eval?.targetWeight ?? 0,
                              min: eval?.minimumAllowed ?? 0,
                              max: eval?.maximumAllowed ?? 0,
                            ),
                          ],

                          const SizedBox(height: 10),
                          Text(
                            s.weighNoTareReminder,
                            textAlign: TextAlign.center,
                            style: AppType.caption.copyWith(
                              fontSize: 10.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Bottom One-Handed Control Dock
                if (ctrl.phase != RecipeWeighPhase.awaitingTare)
                  Container(
                    padding: EdgeInsets.fromLTRB(18, 10, 18, 12 + bottom),
                    decoration: const BoxDecoration(
                      color: AppColors.bgSoft,
                      border: Border(
                        top: BorderSide(color: AppColors.strokeSoft),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (inspectingRecorded)
                          GradientButton(
                            key: const ValueKey('weigh-return-current-btn'),
                            label: s.weighReturnCurrent,
                            icon: LucideIcons.arrowRight,
                            onPressed: ctrl.returnToCurrentStep,
                          )
                        else
                          GradientButton(
                            key: const ValueKey('weigh-next-btn'),
                            label: ctrl.isRevisingPreviousStep
                                ? s.weighSaveRevision
                                : (ctrl.currentIndex + 1 == ctrl.totalSteps
                                    ? s.weighFinish
                                    : s.weighNext),
                            icon: ctrl.currentIndex + 1 == ctrl.totalSteps &&
                                    !ctrl.isRevisingPreviousStep
                                ? LucideIcons.check
                                : LucideIcons.arrowRight,
                            onPressed: ctrl.canConfirmNext ? _handleNext : null,
                          ),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            Expanded(
                              child: _DockButton(
                                key: const ValueKey('weigh-back-btn'),
                                icon: LucideIcons.chevronLeft,
                                label: s.weighBack,
                                onTap: ctrl.canGoBack
                                    ? ctrl.goBackToInspect
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: _DockButton(
                                key: const ValueKey('weigh-pause-btn'),
                                icon: ctrl.isPaused
                                    ? LucideIcons.play
                                    : LucideIcons.pause,
                                label:
                                    ctrl.isPaused ? s.weighResume : s.weighPause,
                                onTap: ctrl.togglePause,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: _DockButton(
                                key: const ValueKey('weigh-reweigh-btn'),
                                icon: LucideIcons.rotateCcw,
                                label: s.weighReweigh,
                                onTap: () => _handleReweigh(ctrl),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: _DockButton(
                                key: const ValueKey('weigh-undo-btn'),
                                icon: LucideIcons.undo2,
                                label: s.weighUndo,
                                onTap: ctrl.canUndo ? ctrl.undoLastStep : null,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VoiceStatusChip extends StatelessWidget {
  const _VoiceStatusChip({required this.active, this.onTap});

  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final color = active ? AppColors.amberSoft : AppColors.textMuted;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: active
                ? AppColors.amber.withValues(alpha: 0.14)
                : AppColors.white06,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: active
                  ? AppColors.amber.withValues(alpha: 0.35)
                  : AppColors.stroke,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                active ? LucideIcons.volume2 : LucideIcons.volumeX,
                size: 13,
                color: color,
              ),
              const SizedBox(width: 5),
              Text(
                active ? s.weighVoiceOn : s.weighVoiceOff,
                style: AppType.caption.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressStrip extends StatelessWidget {
  const _ProgressStrip({required this.ctrl});

  final RecipeWeighingController ctrl;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (var i = 0; i < ctrl.ingredients.length; i++) ...[
            Builder(
              builder: (_) {
                final ing = ctrl.ingredients[i];
                final recorded = ctrl.recordedAt(i);
                final isCurrent = i == ctrl.currentIndex;
                final stateLabel = recorded != null
                    ? s.weighCompletedStep
                    : isCurrent
                        ? s.weighCurrentStep
                        : s.weighPendingStep;
                final Color dotColor = recorded != null
                    ? toleranceStatusColor(recorded.status)
                    : isCurrent
                        ? AppColors.amber
                        : AppColors.textMuted;
                return Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? AppColors.amber.withValues(alpha: 0.14)
                        : AppColors.white06,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isCurrent
                          ? AppColors.amber.withValues(alpha: 0.45)
                          : AppColors.strokeSoft,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: dotColor,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${ing.name} · $stateLabel',
                        style: AppType.caption.copyWith(
                          fontSize: 10.5,
                          fontWeight:
                              isCurrent ? FontWeight.w600 : FontWeight.w500,
                          color: isCurrent
                              ? AppColors.cream
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _TarePromptCard extends StatelessWidget {
  const _TarePromptCard({
    required this.scaleGrams,
    required this.isDemo,
    required this.onTare,
  });

  final double scaleGrams;
  final bool isDemo;
  final VoidCallback onTare;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      radius: 26,
      borderColor: AppColors.amber.withValues(alpha: 0.3),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.amber.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.amber.withValues(alpha: 0.35),
              ),
            ),
            child: const Icon(
              LucideIcons.scale,
              size: 26,
              color: AppColors.amberSoft,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            s.weighPlaceContainerTitle,
            style: AppType.h2.copyWith(fontSize: 22),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            s.weighPlaceContainerBody,
            style: AppType.bodySoft,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          Text(
            formatRecipeGrams(scaleGrams),
            style: AppType.number.copyWith(
              fontSize: 42,
              color: AppColors.cream,
            ),
          ),
          const SizedBox(height: 22),
          GradientButton(
            key: const ValueKey('weigh-tare-btn'),
            label: s.weighTareButton,
            icon: LucideIcons.circleDot,
            onPressed: onTare,
          ),
          if (isDemo) ...[
            const SizedBox(height: 10),
            Text(
              s.simulatedData,
              style: AppType.caption.copyWith(
                fontSize: 11,
                color: AppColors.amberSoft,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroWeightCard extends StatelessWidget {
  const _HeroWeightCard({
    required this.weight,
    required this.cumulative,
    required this.reference,
    required this.isStable,
    required this.isPaused,
    required this.isDisconnected,
    required this.isStale,
    this.eval,
    this.recorded,
  });

  final double weight;
  final double cumulative;
  final double reference;
  final bool isStable;
  final bool isPaused;
  final bool isDisconnected;
  final bool isStale;
  final ToleranceEvaluation? eval;
  final RecipeSessionIngredient? recorded;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final status = recorded?.status ?? eval?.status ?? ToleranceStatus.withinRange;
    final unavailable = isDisconnected || isStale;
    final Color accent = unavailable
        ? AppColors.bad
        : (isPaused ? AppColors.textMuted : toleranceStatusColor(status));

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      radius: 26,
      borderColor: accent.withValues(alpha: 0.35),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accent.withValues(alpha: 0.12),
          AppColors.surface.withValues(alpha: 0.85),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.weighLiveLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: unavailable
                            ? AppColors.bad
                            : (isStable ? AppColors.good : AppColors.warn),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        isPaused
                            ? s.statusPaused
                            : (isStable ? s.weighStable : s.weighUnstable),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.caption.copyWith(
                          fontSize: 10.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  unavailable
                      ? '—'
                      : weight.toStringAsFixed(1),
                  key: const ValueKey('weigh-live-value'),
                  style: AppType.number.copyWith(
                    fontSize: 72,
                    height: 1.0,
                    color: unavailable ? AppColors.textMuted : AppColors.cream,
                    letterSpacing: -2.4,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'g',
                  style: AppType.h2.copyWith(
                    fontSize: 22,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (eval != null) ...[
            const SizedBox(height: 14),
            ToleranceRangeBar(
              targetWeight: eval!.targetWeight,
              minimumAllowed: eval!.minimumAllowed,
              maximumAllowed: eval!.maximumAllowed,
              actualWeight: weight,
              status: status,
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '${s.weighReferenceLabel}: ${formatRecipeGrams(reference)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.caption.copyWith(
                    fontSize: 10.5,
                    color: AppColors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  '${s.weighCumulativeLabel}: ${unavailable ? '—' : formatRecipeGrams(cumulative)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.caption.copyWith(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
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

class _ReliabilityBanner extends StatelessWidget {
  const _ReliabilityBanner({required this.reliability});

  final WeightReliability reliability;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final String message;
    switch (reliability) {
      case WeightReliability.reliable:
        return const SizedBox.shrink();
      case WeightReliability.unstable:
        message = s.weighReliabilityUnstable;
      case WeightReliability.negativeChange:
        message = s.weighReliabilityNegative;
      case WeightReliability.weightRemoved:
        message = s.weighReliabilityRemoved;
      case WeightReliability.disconnected:
        message = s.weighReliabilityDisconnected;
      case WeightReliability.staleData:
        message = s.weighReliabilityStale;
    }
    final isSevere = reliability == WeightReliability.disconnected ||
        reliability == WeightReliability.negativeChange ||
        reliability == WeightReliability.weightRemoved;
    final color = isSevere ? AppColors.bad : AppColors.warn;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.triangleAlert, size: 16, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: AppType.caption.copyWith(fontSize: 11.5, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailCell extends StatelessWidget {
  const _DetailCell({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.label.copyWith(fontSize: 9.5),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.mono.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: valueColor ?? AppColors.cream,
          ),
        ),
      ],
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = enabled
        ? AppColors.textSecondary
        : AppColors.textMuted.withValues(alpha: 0.35);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: AppColors.white06,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: enabled ? AppColors.stroke : AppColors.strokeSoft,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.caption.copyWith(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoScaleStrip extends StatelessWidget {
  const _DemoScaleStrip({
    required this.ctrl,
    required this.target,
    required this.min,
    required this.max,
  });

  final RecipeWeighingController ctrl;
  final double target;
  final double min;
  final double max;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      radius: 16,
      borderColor: AppColors.amber.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.sparkles,
                size: 13,
                color: AppColors.amberSoft,
              ),
              const SizedBox(width: 6),
              Text(
                context.strings.demoSimulatorLabel,
                style: AppType.label.copyWith(
                  fontSize: 9.5,
                  color: AppColors.amberSoft,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _SimChip(
                label: '+1g',
                onTap: () => ctrl.addDemoWeight(1),
              ),
              _SimChip(
                label: '+10g',
                onTap: () => ctrl.addDemoWeight(10),
              ),
              _SimChip(
                label: context.strings.demoSimBelow,
                onTap: () => ctrl.setDemoWeight(
                  ctrl.previousReference + (min > 1 ? min - 1 : 0.5),
                ),
              ),
              _SimChip(
                label: context.strings.demoSimExact,
                onTap: () => ctrl.setDemoWeight(
                  ctrl.previousReference + target,
                ),
              ),
              _SimChip(
                label: context.strings.demoSimAbove,
                onTap: () => ctrl.setDemoWeight(
                  ctrl.previousReference + max + 1,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SimChip extends StatelessWidget {
  const _SimChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.amber.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.amber.withValues(alpha: 0.28)),
        ),
        child: Text(
          label,
          style: AppType.caption.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.amberSoft,
          ),
        ),
      ),
    );
  }
}
