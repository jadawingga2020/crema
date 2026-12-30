import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../analysis/flow_rate_calculator.dart';
import '../l10n/localization.dart';
import '../models/extraction_profile.dart';
import '../models/time_series.dart';
import '../state/brew_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import '../widgets/profiling/flow_window_control.dart';

Future<void> showProfileSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    builder: (_) => const _ProfileSheet(),
  );
}

class _PhaseLimits {
  const _PhaseLimits({
    required this.minLimit,
    required this.maxLimit,
    required this.durationStep,
    required this.targetMin,
    required this.targetMax,
    required this.targetStep,
    required this.targetDecimals,
  });

  final double minLimit;
  final double maxLimit;
  final double durationStep;
  final double targetMin;
  final double targetMax;
  final double targetStep;
  final int targetDecimals;

  static const _defaults = _PhaseLimits(
    minLimit: 0.25,
    maxLimit: 20,
    durationStep: 0.5,
    targetMin: 0.2,
    targetMax: 12,
    targetStep: 0.1,
    targetDecimals: 1,
  );

  static _PhaseLimits of(ExtractionState phase) {
    switch (phase) {
      case ExtractionState.preInfusion:
        return _defaults;
      case ExtractionState.pressureBuildUp:
        return const _PhaseLimits(
          minLimit: 0.2,
          maxLimit: 20,
          durationStep: 0.5,
          targetMin: 0.5,
          targetMax: 7,
          targetStep: 0.05,
          targetDecimals: 2,
        );
      case ExtractionState.mainExtraction:
        return const _PhaseLimits(
          minLimit: 1,
          maxLimit: 120,
          durationStep: 0.5,
          targetMin: 0.5,
          targetMax: 8,
          targetStep: 0.05,
          targetDecimals: 2,
        );
      case ExtractionState.decliningFlow:
        return const _PhaseLimits(
          minLimit: 0.25,
          maxLimit: 40,
          durationStep: 0.5,
          targetMin: 0.2,
          targetMax: 6,
          targetStep: 0.05,
          targetDecimals: 2,
        );
      case ExtractionState.complete:
        return const _PhaseLimits(
          minLimit: 1,
          maxLimit: 240,
          durationStep: 1,
          targetMin: 5,
          targetMax: 120,
          targetStep: 0.5,
          targetDecimals: 1,
        );
      case ExtractionState.idle:
        return _defaults;
    }
  }
}

class _ProfileSheet extends StatefulWidget {
  const _ProfileSheet();

  @override
  State<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<_ProfileSheet> {
  static const _phases = <ExtractionState>[
    ExtractionState.preInfusion,
    ExtractionState.pressureBuildUp,
    ExtractionState.mainExtraction,
    ExtractionState.decliningFlow,
    ExtractionState.complete,
  ];

  late ExtractionProfile _draft;
  late double _flowWindow;

  @override
  void initState() {
    super.initState();
    final brew = context.read<BrewController>();
    _draft = brew.profile;
    _flowWindow = brew.flowWindowSeconds;
  }

  void _updatePhase(ExtractionState phase, PhaseConfig config) {
    setState(() => _draft = _draft.copyWithPhase(phase, config));
  }

  void _reset() {
    setState(() {
      _draft = ExtractionProfile.defaults;
      _flowWindow = FlowRateCalculator.defaultWindowSeconds;
    });
  }

  void _save() {
    final brew = context.read<BrewController>();
    brew.setProfile(_draft);
    brew.setFlowWindow(_flowWindow);
    Navigator.pop(context);
  }

  double _stepValue(double current, double delta, double min, double max) {
    final raw = current + delta;
    return (raw.clamp(min, max) * 100).roundToDouble() / 100;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: AppColors.bgSoft,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        border: Border(top: BorderSide(color: AppColors.stroke)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.white24,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.profileTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.h2.copyWith(fontSize: 23),
                          ),
                        ),
                        _CloseButton(onTap: () => Navigator.pop(context)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      s.profileSubtitle,
                      style: AppType.caption.copyWith(
                        fontSize: 11,
                        height: 1.4,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final phase in _phases) ...[
                      _PhaseEditor(
                        phase: phase,
                        config: _draft.configFor(phase),
                        limits: _PhaseLimits.of(phase),
                        onConfig: (config) => _updatePhase(phase, config),
                        stepValue: _stepValue,
                      ),
                      const SizedBox(height: 8),
                    ],
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                      decoration: BoxDecoration(
                        color: AppColors.white06,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.strokeSoft),
                      ),
                      child: FlowWindowControl(
                        value: _flowWindow,
                        onChanged: (value) =>
                            setState(() => _flowWindow = value),
                        showTitle: false,
                        showHint: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 12 + bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KeyedSubtree(
                    key: const ValueKey('profile-save'),
                    child: GradientButton(
                      label: s.profileSave,
                      icon: LucideIcons.check,
                      height: 52,
                      radius: 18,
                      onPressed: _save,
                    ),
                  ),
                  const SizedBox(height: 6),
                  GestureDetector(
                    key: const ValueKey('profile-reset'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _reset,
                    child: Container(
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.white06,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            s.profileReset,
                            style: AppType.body.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhaseEditor extends StatelessWidget {
  const _PhaseEditor({
    required this.phase,
    required this.config,
    required this.limits,
    required this.onConfig,
    required this.stepValue,
  });

  final ExtractionState phase;
  final PhaseConfig config;
  final _PhaseLimits limits;
  final ValueChanged<PhaseConfig> onConfig;
  final double Function(double, double, double, double) stepValue;

  String get _keyName {
    switch (phase) {
      case ExtractionState.preInfusion:
        return 'pre';
      case ExtractionState.pressureBuildUp:
        return 'build';
      case ExtractionState.mainExtraction:
        return 'main';
      case ExtractionState.decliningFlow:
        return 'decline';
      case ExtractionState.complete:
        return 'complete';
      case ExtractionState.idle:
        return 'idle';
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final min = config.minSeconds;
    final max = config.maxSeconds;
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 8),
      decoration: BoxDecoration(
        color: AppColors.white06,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.strokeSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.amber,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.phaseName(phase),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
              ),
              Text(
                s.phaseUnit(phase),
                style: AppType.caption.copyWith(
                  fontSize: 9,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: _Stepper(
                  label: s.profileDurationMin,
                  value: _trimSeconds(min),
                  onMinus: () => onConfig(config.copyWith(
                    minSeconds: stepValue(
                      min,
                      -limits.durationStep,
                      limits.minLimit,
                      max,
                    ),
                  )),
                  onPlus: () => onConfig(config.copyWith(
                    minSeconds: stepValue(
                      min,
                      limits.durationStep,
                      limits.minLimit,
                      max,
                    ),
                  )),
                  minusKey: ValueKey('profile-$_keyName-min-minus'),
                  plusKey: ValueKey('profile-$_keyName-min-plus'),
                ),
              ),
              Expanded(
                child: _Stepper(
                  label: s.profileDurationMax,
                  value: _trimSeconds(max),
                  onMinus: () => onConfig(config.copyWith(
                    maxSeconds: stepValue(
                      max,
                      -limits.durationStep,
                      min,
                      limits.maxLimit,
                    ),
                  )),
                  onPlus: () => onConfig(config.copyWith(
                    maxSeconds: stepValue(
                      max,
                      limits.durationStep,
                      min,
                      limits.maxLimit,
                    ),
                  )),
                  minusKey: ValueKey('profile-$_keyName-max-minus'),
                  plusKey: ValueKey('profile-$_keyName-max-plus'),
                ),
              ),
              Expanded(
                child: _Stepper(
                  label: s.profileTarget,
                  value: config.target.toStringAsFixed(limits.targetDecimals),
                  onMinus: () => onConfig(config.copyWith(
                    target: stepValue(
                      config.target,
                      -limits.targetStep,
                      limits.targetMin,
                      limits.targetMax,
                    ),
                  )),
                  onPlus: () => onConfig(config.copyWith(
                    target: stepValue(
                      config.target,
                      limits.targetStep,
                      limits.targetMin,
                      limits.targetMax,
                    ),
                  )),
                  minusKey: ValueKey('profile-$_keyName-target-minus'),
                  plusKey: ValueKey('profile-$_keyName-target-plus'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _trimSeconds(double value) {
    final fixed = value.toStringAsFixed(1);
    return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
    required this.minusKey,
    required this.plusKey,
  });

  final String label;
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final Key minusKey;
  final Key plusKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.label.copyWith(fontSize: 9.5, letterSpacing: 0.5),
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            _StepButton(
              key: minusKey,
              icon: LucideIcons.minus,
              onTap: onMinus,
            ),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      value,
                      maxLines: 1,
                      style: AppType.mono.copyWith(fontSize: 12.5),
                    ),
                  ),
                ),
              ),
            ),
            _StepButton(
              key: plusKey,
              icon: LucideIcons.plus,
              onTap: onPlus,
            ),
          ],
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({super.key, required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: icon == LucideIcons.minus ? 'Decrease' : 'Increase',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 30,
          height: 36,
          child: Center(
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.white06,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.stroke),
              ),
              child: Icon(icon, size: 13, color: AppColors.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).closeButtonTooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.white06,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.stroke),
          ),
          child: const Icon(
            LucideIcons.x,
            size: 16,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
