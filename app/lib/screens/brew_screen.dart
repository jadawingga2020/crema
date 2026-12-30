import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../l10n/localization.dart';
import '../models/shot.dart';
import '../models/time_series.dart';
import '../services/ble/scale_controller.dart';
import '../state/brew_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/connection_chip.dart';
import '../widgets/crema_logo.dart';
import '../widgets/espresso/espresso_animation_state.dart';
import '../widgets/espresso/espresso_extraction_animation.dart';
import '../widgets/glass_card.dart';
import '../widgets/profiling/graph_card.dart';
import 'connect_sheet.dart';
import 'extraction_lab_screen.dart';
import 'recipe_sheet.dart';
import 'result_screen.dart';

class BrewScreen extends StatefulWidget {
  const BrewScreen({super.key, this.onGoHistory, this.visible = true});

  final VoidCallback? onGoHistory;
  final bool visible;

  @override
  State<BrewScreen> createState() => _BrewScreenState();
}

class _BrewScreenState extends State<BrewScreen> with WidgetsBindingObserver {
  late final BrewController _brew;
  StreamSubscription<Shot>? _sub;
  bool _navigating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _brew = context.read<BrewController>();
    _sub = _brew.finishedShots.listen(_openResult);
  }

  @override
  void didUpdateWidget(covariant BrewScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible && !widget.visible) {
      // Leaving the Live Shot tab must not leave a hidden preparation or
      // running extraction unattended.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_brew.isArmed || _brew.isCountingDown || _brew.isPreInfusing) {
          _brew.cancel();
        } else if (_brew.isExtracting && !_brew.isPaused) {
          _brew.pause();
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (mounted) setState(() {});
      return;
    }
    // `inactive` is transient on Android: permission dialogs, the notification
    // shade or the app switcher trigger it while the app is still visible.
    if (state == AppLifecycleState.inactive) return;
    if (state != AppLifecycleState.paused &&
        state != AppLifecycleState.hidden &&
        state != AppLifecycleState.detached) {
      return;
    }
    // Keep the shot clock and scale in sync when the app leaves the
    // foreground. The user chooses when to resume.
    if (_brew.isArmed || _brew.isCountingDown || _brew.isPreInfusing) {
      _brew.cancel();
    } else if (_brew.isExtracting && !_brew.isPaused) {
      _brew.pause();
    }
  }

  Future<void> _openResult(Shot shot) async {
    if (!mounted || _navigating) return;
    _navigating = true;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ResultScreen(shot: shot)));
    _navigating = false;
    if (mounted) context.read<BrewController>().reset();
  }

  void _start() {
    final brew = context.read<BrewController>();
    final scale = context.read<ScaleController>();
    if (brew.isExtracting) return;
    if (brew.isArmed || brew.isCountingDown || brew.isPreInfusing) {
      if (brew.haptics) HapticFeedback.selectionClick();
      brew.cancel();
      return;
    }
    if (scale.status == ScaleStatus.disconnected) {
      showConnectSheet(context);
      return;
    }
    if (scale.status == ScaleStatus.connecting) return;
    if (brew.blockedByOtherMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.recipeScaleOwnedByRecipe)),
      );
      return;
    }
    if (brew.haptics) HapticFeedback.mediumImpact();
    // Full v16 smart workflow for both real BLE scales and demo mode:
    // ARMED -> COUNTDOWN -> PRE_INFUSION -> EXTRACTION -> COMPLETED.
    brew.arm();
  }

  void _stop() {
    final brew = context.read<BrewController>();
    if (brew.isExtracting) {
      if (brew.haptics) HapticFeedback.mediumImpact();
      brew.stop();
    }
  }

  void _pauseResume() {
    final brew = context.read<BrewController>();
    if (!brew.isExtracting) return;
    if (brew.isPaused) {
      brew.resume();
    } else {
      brew.pause();
    }
  }

  void _tare() {
    final brew = context.read<BrewController>();
    if (brew.blockedByOtherMode) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.strings.recipeScaleOwnedByRecipe)),
        );
      return;
    }
    final scale = context.read<ScaleController>();
    if (scale.status == ScaleStatus.disconnected) {
      showConnectSheet(context);
      return;
    }
    scale.tare();
    HapticFeedback.selectionClick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brew = context.watch<BrewController>();
    final scale = context.watch<ScaleController>();
    final s = context.strings;
    final hasScale = scale.isConnected || scale.isDemo;
    final active = brew.isActive;
    final done = brew.isCompleted;
    final weight = active || done
        ? brew.yieldGrams
        : hasScale
        ? math.max(0.0, scale.grams)
        : 0.0;
    final totalTimer = brew.totalElapsed;
    final extractionTimer = brew.extractionElapsed;
    final preInfusionTimer = brew.preInfusionElapsed;

    final status = _statusOf(brew, scale, s);
    final hint = _hintOf(brew, scale, s);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final compactScene =
        brew.isArmed ||
        brew.isCountingDown ||
        brew.isPreInfusing ||
        brew.isExtracting;
    final sceneHeight = compactScene
        ? (screenHeight * 0.215).clamp(186.0, 208.0)
        : (screenHeight * 0.315).clamp(254.0, 298.0);
    // Scaffold already reports the navigation bar height in the body's
    // MediaQuery padding. Add only a small gap so the controls sit just above
    // the nav instead of floating in a large empty band.
    final bottomInset = MediaQuery.paddingOf(context).bottom + 10;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              key: const ValueKey('brew-scroll'),
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(scale: scale),
                  const SizedBox(height: 8),
                  _LiveTitle(
                    brew: brew,
                    status: status,
                    onRecipe: () => showRecipeSheet(context),
                  ),
                  const SizedBox(height: 8),
                  _SceneCard(
                    brew: brew,
                    height: sceneHeight,
                    target: brew.target,
                  ),
                  const SizedBox(height: 8),
                  _TimerRow(
                    brew: brew,
                    timer: totalTimer,
                    preInfusion: preInfusionTimer,
                    extraction: extractionTimer,
                    status: status,
                  ),
                  const SizedBox(height: 6),
                  _Measurements(
                    brew: brew,
                    weight: weight,
                    hasScale: hasScale,
                  ),
                  const SizedBox(height: 6),
                  _GraphCard(brew: brew),
                ],
              ),
            ),
          ),
          _ControlDock(
            hint: hint,
            bottomInset: bottomInset,
            child: _Controls(
              phase: brew.phase,
              paused: brew.isPaused,
              cancelling:
                  brew.isArmed || brew.isCountingDown || brew.isPreInfusing,
              enabled: scale.status != ScaleStatus.connecting,
              onStart: _start,
              onPause: _pauseResume,
              onStop: _stop,
              onTare: _tare,
              onRecipe: () => showRecipeSheet(context),
            ),
          ),
        ],
      ),
    );
  }

  ({String label, Color color}) _statusOf(
    BrewController brew,
    ScaleController scale,
    AppStrings s,
  ) {
    if (brew.scaleLost) {
      return (label: s.scaleStatusLost, color: AppColors.bad);
    }
    if (brew.isArmed) {
      return (label: s.statusPreparing, color: AppColors.amberSoft);
    }
    if (brew.isCountingDown) {
      return (label: s.statusStartMachine, color: AppColors.amber);
    }
    if (brew.isPreInfusing) {
      return (label: s.statusPreInfusionInProgress, color: AppColors.amberSoft);
    }
    if (brew.isExtracting) {
      if (brew.isPaused) {
        return (label: s.statusPaused, color: AppColors.warn);
      }
      if (brew.targetReached) {
        return (label: s.statusTargetReached, color: AppColors.good);
      }
      return (
        label: s.statusCoffeeFlowing,
        color: AppColors.amber,
      );
    }
    if (brew.isCompleted) {
      return (label: s.statusShotCompleted, color: AppColors.good);
    }
    if (scale.status == ScaleStatus.demo) {
      return (label: s.statusDemoMode, color: AppColors.amber);
    }
    if (scale.status == ScaleStatus.connected) {
      return (label: s.statusReadyToPull, color: AppColors.good);
    }
    if (scale.status == ScaleStatus.connecting) {
      return (label: s.statusConnecting, color: AppColors.warn);
    }
    return (label: s.statusNoScale, color: AppColors.textMuted);
  }

  String _hintOf(BrewController brew, ScaleController scale, AppStrings s) {
    if (brew.scaleLost) return s.scaleStatusLost;
    if (brew.isArmed) return s.hintPreparing;
    if (brew.isCountingDown) return s.hintCountdown;
    if (brew.isPreInfusing) return s.waitingFirstDrip;
    if (brew.isExtracting) {
      if (brew.isPaused) return s.hintOnHold;
      if (brew.targetReached) return s.hintTargetReached;
      if (brew.autoStop) {
        return brew.autoFinish
            ? s.hintStopsAt(brew.target)
            : s.hintAutoStops(brew.target);
      }
      return brew.autoFinish ? s.hintFlowEnds : s.hintStopManually(brew.target);
    }
    if (brew.isCompleted) return s.hintSaved;
    if (scale.status == ScaleStatus.demo) return s.hintDemo;
    if (scale.status == ScaleStatus.disconnected) return s.hintDisconnected;
    return s.hintPlaceCup;
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.scale});

  final ScaleController scale;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Row(
      children: [
        if (canPop) ...[
          _GlassCircle(
            icon: LucideIcons.chevronLeft,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 10),
        ] else
          const CremaLogo(fontSize: 25),
        const Spacer(),
        ConnectionChip(
          status: scale.status,
          name: scale.deviceName,
          onTap: () => showConnectSheet(context),
        ),
      ],
    );
  }
}

class _GlassCircle extends StatelessWidget {
  const _GlassCircle({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.white06,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.stroke),
        ),
        child: Icon(icon, size: 18, color: AppColors.textSecondary),
      ),
    );
  }
}

class _LiveTitle extends StatelessWidget {
  const _LiveTitle({
    required this.brew,
    required this.status,
    required this.onRecipe,
  });

  final BrewController brew;
  final ({String label, Color color}) status;
  final VoidCallback onRecipe;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.liveShotLabel,
                style: AppType.label.copyWith(
                  fontSize: 10,
                  letterSpacing: 1.8,
                  color: AppColors.amber,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      _title(s),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.h2.copyWith(fontSize: 22),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusDot(color: status.color),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          key: const ValueKey('brew-recipe-chip'),
          onTap: onRecipe,
          child: Container(
            padding: const EdgeInsets.fromLTRB(11, 7, 9, 7),
            decoration: BoxDecoration(
              color: AppColors.white06,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.stroke),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  s.recipeLabel,
                  style: AppType.label.copyWith(
                    fontSize: 9.5,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${brew.dose.toStringAsFixed(1)}g · ${formatBrewRatio(brew.ratio)}',
                      style: AppType.mono.copyWith(
                        fontSize: 11.5,
                        color: AppColors.cream,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      LucideIcons.pencil,
                      size: 11,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _title(AppStrings s) {
    if (brew.isExtracting && brew.isPaused) return s.titleOnHold;
    if (brew.isExtracting) {
      return brew.targetReached ? s.titleReadyToStop : s.titlePullingShot;
    }
    if (brew.isCompleted) return s.titleShotComplete;
    return s.titleLiveShot;
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final muted = color == AppColors.textMuted;
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          if (!muted)
            BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8),
        ],
      ),
    );
  }
}

class _SceneCard extends StatelessWidget {
  const _SceneCard({
    required this.brew,
    required this.height,
    required this.target,
  });

  final BrewController brew;
  final double height;
  final double target;

  EspressoAnimationState get _state {
    if (brew.isCompleted) {
      return EspressoAnimationState.complete;
    }
    if (brew.isPreInfusing) {
      return EspressoAnimationState.preInfusion;
    }
    if (!brew.isExtracting) return EspressoAnimationState.idle;
    // Follow the phase confirmed by measured weight/flow instead of a timer
    // or yield heuristic. Build-up, main extraction and declining flow all
    // share the active-extraction scene.
    final phase = brew.liveAnalysis.activePhase;
    if (phase == ExtractionState.idle) {
      return EspressoAnimationState.extracting;
    }
    return espressoAnimationForPhase(phase);
  }

  @override
  Widget build(BuildContext context) {
    final visible = brew.isActive || brew.isCompleted;
    final showSceneBadge = !(brew.isArmed || brew.isCountingDown);
    return GlassCard(
      padding: EdgeInsets.zero,
      radius: 28,
      clip: true,
      child: AnimatedContainer(
        key: const ValueKey('brew-scene'),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        height: height,
        color: const Color(0xFF080706),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 3),
              color: const Color(0xFF080706),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: showSceneBadge
                          ? _SceneStatePill(
                              state: _state,
                              paused: brew.isPaused,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _TargetPill(target: target, reached: brew.targetReached),
                ],
              ),
            ),
            Expanded(
              child: EspressoExtractionAnimation(
                state: _state,
                progress: visible ? brew.progress : 0,
                flow: brew.isExtracting && !brew.isPaused
                    ? brew.currentFlow
                    : 0,
                yieldGrams: visible ? brew.yieldGrams : 0,
                paused: brew.isPaused,
                showStateBadge: false,
                borderRadius: BorderRadius.zero,
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
              decoration: const BoxDecoration(
                color: Color(0xFF0B0907),
                border: Border(
                  top: BorderSide(color: AppColors.strokeSoft),
                ),
              ),
              child: _SceneCaption(
                brew: brew,
                visible: visible,
                waiting:
                    brew.isArmed || brew.isCountingDown || brew.isPreInfusing,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SceneStatePill extends StatelessWidget {
  const _SceneStatePill({required this.state, required this.paused});

  final EspressoAnimationState state;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final (label, color) = _labelAndColor(s);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.55),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.label.copyWith(
                fontSize: 9.5,
                letterSpacing: 0.9,
                color: AppColors.cream.withValues(alpha: 0.92),
              ),
            ),
          ),
        ],
      ),
    );
  }

  (String, Color) _labelAndColor(AppStrings s) {
    if (paused) return (s.animPaused, AppColors.warn);
    switch (state) {
      case EspressoAnimationState.idle:
        return (s.animReadyToBrew, AppColors.textSecondary);
      case EspressoAnimationState.preInfusion:
        return (s.animPreInfusion, AppColors.amberSoft);
      case EspressoAnimationState.extracting:
        return (s.animExtracting, AppColors.amber);
      case EspressoAnimationState.complete:
        return (s.animShotComplete, AppColors.good);
    }
  }
}

class _TargetPill extends StatelessWidget {
  const _TargetPill({required this.target, required this.reached});

  final double target;
  final bool reached;

  @override
  Widget build(BuildContext context) {
    final color = reached ? AppColors.good : AppColors.amberSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.target, size: 11, color: color),
          const SizedBox(width: 5),
          Text(
            '${target.toStringAsFixed(1)} g',
            style: AppType.mono.copyWith(fontSize: 11, color: color),
          ),
        ],
      ),
    );
  }
}

class _SceneCaption extends StatelessWidget {
  const _SceneCaption({
    required this.brew,
    required this.visible,
    required this.waiting,
  });

  final BrewController brew;
  final bool visible;
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    if (waiting) {
      return Row(
        children: [
          const Icon(LucideIcons.timer, size: 13, color: AppColors.amberSoft),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              s.sceneWaitingDrop,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.caption.copyWith(
                fontSize: 10.5,
                color: AppColors.amberSoft,
              ),
            ),
          ),
        ],
      );
    }
    if (!visible) {
      return Row(
        children: [
          const Icon(LucideIcons.coffee, size: 13, color: AppColors.textMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              s.emptyGlass,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.caption.copyWith(
                fontSize: 10.5,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: brew.isPaused ? AppColors.warn : AppColors.amber,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            brew.isPaused
                ? s.frozenFrame
                : s.fillingPercent((brew.progress * 100).round()),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.caption.copyWith(
              fontSize: 10.5,
              color: AppColors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}

class _TimerRow extends StatelessWidget {
  const _TimerRow({
    required this.brew,
    required this.timer,
    required this.preInfusion,
    required this.extraction,
    required this.status,
  });

  final BrewController brew;
  final double timer;
  final double preInfusion;
  final double extraction;
  final ({String label, Color color}) status;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final showBreakdown = brew.isRunning || brew.isCompleted;
    final countdownSeconds = brew.isCountingDown
        ? brew.countdownRemaining
              .ceil()
              .clamp(1, math.max(1, brew.countdownSeconds))
        : 0;
    final activePill =
        brew.isArmed ||
        brew.isCountingDown ||
        brew.isPreInfusing ||
        (brew.isExtracting && !brew.isPaused);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.totalTime,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label.copyWith(
                      fontSize: 10,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      key: const ValueKey('brew-total-timer'),
                      formatDuration(timer),
                      maxLines: 1,
                      style: AppType.number.copyWith(
                        fontSize: 40,
                        height: 1,
                        letterSpacing: -2.0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 6,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (brew.isCountingDown) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.amberSoft.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.amberSoft.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.timer,
                              size: 11,
                              color: AppColors.amberSoft,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              key: const ValueKey('brew-countdown'),
                              context.strings.countdownOption(
                                countdownSeconds.toInt(),
                              ),
                              style: AppType.mono.copyWith(
                                fontSize: 12.5,
                                height: 1.0,
                                color: AppColors.cream,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    _StatusPill(status: status, active: activePill),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (showBreakdown) ...[
          const SizedBox(height: 3),
          Text(
            s.timeBreakdown(preInfusion, extraction),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.caption.copyWith(
              fontSize: 10.5,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.active});

  final ({String label, Color color}) status;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final muted = status.color == AppColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: active ? 0.12 : 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: status.color.withValues(alpha: active ? 0.28 : 0.16),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: status.color,
              boxShadow: [
                if (!muted)
                  BoxShadow(
                    color: status.color.withValues(alpha: 0.55),
                    blurRadius: 6,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              status.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.caption.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: muted ? AppColors.textSecondary : AppColors.cream,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Measurements extends StatelessWidget {
  const _Measurements({
    required this.brew,
    required this.weight,
    required this.hasScale,
  });

  final BrewController brew;
  final double weight;
  final bool hasScale;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final active = brew.isActive;
    final done = brew.isCompleted;
    final showingYield = active || done;
    final avgFlow = active || done ? brew.averageFlow : 0.0;
    final showScaleValue = showingYield || hasScale;

    return GlassCard(
      key: const ValueKey('brew-measurements'),
      padding: const EdgeInsets.fromLTRB(9, 9, 9, 9),
      radius: 20,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 10,
            child: _Measure(
              label: s.scaleLabel,
              value: showScaleValue
                  ? weight.toStringAsFixed(1)
                  : s.unavailableValue,
              unit: showScaleValue ? 'g' : null,
              accent: showScaleValue
                  ? (showingYield ? AppColors.cream : AppColors.textSecondary)
                  : AppColors.textMuted,
            ),
          ),
          const _MeasureDivider(),
          Expanded(
            flex: 13,
            child: _Measure(
              key: const ValueKey('brew-preinfusion-metric'),
              label: s.preInfusionLabel,
              value: formatDuration(brew.preInfusionElapsed),
              valueFontSize: 15,
              accent: brew.isPreInfusing
                  ? AppColors.amber
                  : (brew.preInfusionElapsed > 0
                      ? AppColors.amberSoft
                      : AppColors.textMuted),
            ),
          ),
          const _MeasureDivider(),
          Expanded(
            flex: 10,
            child: _Measure(
              label: s.yieldLabel,
              value: brew.yieldGrams.toStringAsFixed(1),
              unit: 'g',
              accent: showingYield ? AppColors.amberSoft : AppColors.textMuted,
            ),
          ),
          const _MeasureDivider(),
          Expanded(
            flex: 11,
            child: _Measure(
              label: s.avgFlowLabel,
              value: avgFlow.toStringAsFixed(2),
              unit: 'g/s',
            ),
          ),
          const _MeasureDivider(),
          Expanded(
            flex: 10,
            child: _Measure(
              label: s.targetLabel,
              value: brew.target.toStringAsFixed(1),
              unit: 'g',
              accent: brew.targetReached
                  ? AppColors.good
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _Measure extends StatelessWidget {
  const _Measure({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.accent = AppColors.cream,
    this.valueFontSize = 17,
  });

  final String label;
  final String value;
  final String? unit;
  final Color accent;
  final double valueFontSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            maxLines: 1,
            style: AppType.label.copyWith(fontSize: 9.5, letterSpacing: 0.4),
          ),
        ),
        const SizedBox(height: 2),
        SizedBox(
          height: 19,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: value,
                      style: AppType.number.copyWith(
                        fontSize: valueFontSize,
                        height: 1.05,
                        color: accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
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
          ),
        ),
      ],
    );
  }
}

class _MeasureDivider extends StatelessWidget {
  const _MeasureDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.fromLTRB(4, 2, 4, 0),
      color: AppColors.stroke,
    );
  }
}

class _GraphCard extends StatelessWidget {
  const _GraphCard({required this.brew});

  final BrewController brew;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final active = brew.isBrewing;

    return ExtractionGraphCard(
      key: const ValueKey('brew-graph-card'),
      analysis: brew.liveAnalysis,
      live: true,
      title: s.extractionGraph,
      targetYield: brew.target,
      firstDripTime: brew.firstDripTime,
      trailing: _LivePill(
        active: active,
        paused: brew.isExtracting && brew.isPaused,
        preInfusing: brew.isPreInfusing,
        armed: brew.isArmed || brew.isCountingDown,
      ),
      // Classic v13 sizing with the unified multi-series live extraction graph.
      singleHeight: 174,
      comparePanelHeight: 112,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ThinDivider(),
          const SizedBox(height: 2),
          GestureDetector(
            key: const ValueKey('brew-open-lab'),
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ExtractionLabScreen()),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.flaskConical,
                    size: 14,
                    color: AppColors.amberSoft,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      s.openExtractionLab,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.caption.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.amberSoft,
                      ),
                    ),
                  ),
                  const Icon(
                    LucideIcons.chevronRight,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LivePill extends StatelessWidget {
  const _LivePill({
    required this.active,
    required this.paused,
    required this.preInfusing,
    required this.armed,
  });

  final bool active;
  final bool paused;
  final bool preInfusing;
  final bool armed;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final highlighted = active || paused || preInfusing || armed;
    final color = paused
        ? AppColors.warn
        : active
        ? AppColors.amber
        : (preInfusing || armed)
        ? AppColors.amberSoft
        : AppColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: highlighted ? 0.10 : 0.0),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: highlighted
              ? color.withValues(alpha: 0.22)
              : AppColors.strokeSoft,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 5),
          Text(
            paused
                ? s.holdPill
                : active
                ? s.livePill
                : preInfusing
                ? s.prePill
                : armed
                ? s.armedPill
                : s.idlePill,
            style: AppType.label.copyWith(
              fontSize: 9.5,
              letterSpacing: 0.8,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlDock extends StatelessWidget {
  const _ControlDock({
    required this.hint,
    required this.bottomInset,
    required this.child,
  });

  final String hint;
  final double bottomInset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('brew-dock'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.bg.withValues(alpha: 0),
            AppColors.bg.withValues(alpha: 0.94),
            AppColors.bg,
          ],
          stops: const [0, 0.34, 0.7],
        ),
      ),
      padding: EdgeInsets.fromLTRB(20, 6, 20, bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppType.caption.copyWith(
              fontSize: 11,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.phase,
    required this.paused,
    required this.cancelling,
    required this.enabled,
    required this.onStart,
    required this.onPause,
    required this.onStop,
    required this.onTare,
    required this.onRecipe,
  });

  final BrewPhase phase;
  final bool paused;
  final bool cancelling;
  final bool enabled;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onStop;
  final VoidCallback onTare;
  final VoidCallback onRecipe;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    if (phase == BrewPhase.extraction) {
      return Row(
        children: [
          Expanded(
            child: _ActionButton(
              label: paused ? s.resume : s.pause,
              icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              onTap: onPause,
              secondary: true,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ActionButton(
              label: s.stop,
              icon: Icons.stop_rounded,
              onTap: onStop,
              secondary: false,
            ),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RoundControl(
          icon: LucideIcons.rotateCcw,
          label: s.tare,
          onTap: enabled ? onTare : null,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _StartButton(
            onTap: enabled ? onStart : null,
            armed: cancelling,
          ),
        ),
        const SizedBox(width: 16),
        _RoundControl(
          icon: LucideIcons.target,
          label: s.recipe,
          onTap: onRecipe,
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.secondary,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          gradient: secondary ? null : AppGradients.amber,
          color: secondary ? AppColors.surfaceHigh : null,
          borderRadius: BorderRadius.circular(18),
          border: secondary ? Border.all(color: AppColors.strokeStrong) : null,
          boxShadow: secondary
              ? null
              : [
                  BoxShadow(
                    color: AppColors.amber.withValues(alpha: 0.24),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 22,
              color: secondary ? AppColors.cream : const Color(0xFF2A1908),
            ),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: secondary ? AppColors.cream : const Color(0xFF2A1908),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StartButton extends StatelessWidget {
  const _StartButton({this.onTap, this.armed = false});

  final VoidCallback? onTap;
  final bool armed;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final foreground = armed ? AppColors.amberSoft : const Color(0xFF2A1908);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: enabled ? 1 : 0.4,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: double.infinity,
              height: 58,
              decoration: BoxDecoration(
                gradient: armed ? null : AppGradients.amber,
                color: armed ? AppColors.surfaceHigh : null,
                borderRadius: BorderRadius.circular(20),
                border: armed
                    ? Border.all(
                        color: AppColors.amberSoft.withValues(alpha: 0.45),
                      )
                    : null,
                boxShadow: armed
                    ? null
                    : [
                        BoxShadow(
                          color: AppColors.amber.withValues(alpha: 0.28),
                          blurRadius: 26,
                          offset: const Offset(0, 10),
                        ),
                      ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    armed ? Icons.close_rounded : Icons.play_arrow_rounded,
                    size: 26,
                    color: foreground,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      armed ? context.strings.cancelArm : context.strings.start,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontFamilyFallback: AppType.thaiFallback,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RoundControl extends StatelessWidget {
  const _RoundControl({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: enabled ? 1 : 0.35,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 52,
              height: 52,
              margin: const EdgeInsets.only(top: 3),
              decoration: BoxDecoration(
                color: AppColors.white06,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.stroke),
              ),
              child: Icon(icon, size: 19, color: AppColors.textSecondary),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          label,
          style: AppType.caption.copyWith(
            fontSize: 10,
            color: enabled ? AppColors.textSecondary : AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}
