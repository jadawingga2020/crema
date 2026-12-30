import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../l10n/localization.dart';
import '../state/brew_controller.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/glass_card.dart';
import '../widgets/gradient_button.dart';

Future<void> showRecipeSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    builder: (_) => const _RecipeSheet(),
  );
}

class _RecipeSheet extends StatefulWidget {
  const _RecipeSheet();

  @override
  State<_RecipeSheet> createState() => _RecipeSheetState();
}

class _RecipeSheetState extends State<_RecipeSheet> {
  static const _ratios = [1.5, 2.0, 2.5, 3.0];
  static const _minDose = 8.0;
  static const _maxDose = 40.0;
  static const _minRatio = 1.0;
  static const _maxRatio = 4.0;
  static const _doseStep = 0.5;
  static const _ratioStep = 0.1;
  static const _targetStep = 0.5;

  late double _dose;
  late double _ratio;

  late final TextEditingController _doseCtrl;
  late final TextEditingController _ratioCtrl;
  late final TextEditingController _targetCtrl;

  late final FocusNode _doseFocus;
  late final FocusNode _ratioFocus;
  late final FocusNode _targetFocus;

  String? _doseError;
  String? _ratioError;
  String? _targetError;

  @override
  void initState() {
    super.initState();
    final brew = context.read<BrewController>();
    _dose = brew.dose.clamp(_minDose, _maxDose).toDouble();
    _ratio = brew.ratio.clamp(_minRatio, _maxRatio).toDouble();

    _doseCtrl = TextEditingController(text: _formatGrams(_dose));
    _ratioCtrl = TextEditingController(text: formatRatioNumber(_ratio));
    _targetCtrl = TextEditingController(text: _formatGrams(_target));

    _doseFocus = FocusNode()..addListener(_onDoseFocusChange);
    _ratioFocus = FocusNode()..addListener(_onRatioFocusChange);
    _targetFocus = FocusNode()..addListener(_onTargetFocusChange);
  }

  @override
  void dispose() {
    _doseFocus.removeListener(_onDoseFocusChange);
    _ratioFocus.removeListener(_onRatioFocusChange);
    _targetFocus.removeListener(_onTargetFocusChange);
    _doseFocus.dispose();
    _ratioFocus.dispose();
    _targetFocus.dispose();
    _doseCtrl.dispose();
    _ratioCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  double get _target => _dose * _ratio;
  double get _minTarget => _dose * _minRatio;
  double get _maxTarget => _dose * _maxRatio;

  static String _formatGrams(double value) {
    final safe = value.isFinite ? value : 0.0;
    final tenths = safe * 10;
    if ((tenths - tenths.roundToDouble()).abs() > 0.001) {
      return safe.toStringAsFixed(2);
    }
    return safe.toStringAsFixed(1);
  }

  static double? _parseInput(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    final value = double.tryParse(normalized);
    if (value == null || !value.isFinite) return null;
    return value;
  }

  void _setControllerText(TextEditingController ctrl, String text) {
    if (ctrl.text == text) return;
    ctrl.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onDoseFocusChange() {
    if (!mounted) return;
    if (!_doseFocus.hasFocus && _doseError == null) {
      final parsed = _parseInput(_doseCtrl.text);
      if (parsed != null && parsed >= _minDose && parsed <= _maxDose) {
        _setControllerText(_doseCtrl, _formatGrams(_dose));
      }
    }
    setState(() {});
  }

  void _onRatioFocusChange() {
    if (!mounted) return;
    if (!_ratioFocus.hasFocus && _ratioError == null) {
      final parsed = _parseInput(_ratioCtrl.text);
      if (parsed != null && parsed >= _minRatio && parsed <= _maxRatio) {
        _setControllerText(_ratioCtrl, formatRatioNumber(_ratio));
      }
    }
    setState(() {});
  }

  void _onTargetFocusChange() {
    if (!mounted) return;
    if (!_targetFocus.hasFocus && _targetError == null) {
      final parsed = _parseInput(_targetCtrl.text);
      if (parsed != null &&
          parsed >= _minTarget - 1e-6 &&
          parsed <= _maxTarget + 1e-6) {
        _setControllerText(_targetCtrl, _formatGrams(_target));
      }
    }
    setState(() {});
  }

  void _unfocusAll() {
    FocusScope.of(context).unfocus();
  }

  void _stepDose(double delta) {
    _unfocusAll();
    final next = (((_dose + delta) * 10).roundToDouble() / 10)
        .clamp(_minDose, _maxDose)
        .toDouble();
    setState(() {
      _dose = next;
      _doseError = null;
      _targetError = null;
      _setControllerText(_doseCtrl, _formatGrams(_dose));
      _setControllerText(_targetCtrl, _formatGrams(_target));
    });
  }

  void _onDoseChanged(String raw) {
    final s = context.strings;
    final parsed = _parseInput(raw);
    if (raw.trim().isEmpty) {
      setState(() => _doseError = s.recipeDoseRange);
      return;
    }
    if (parsed == null || parsed < _minDose || parsed > _maxDose) {
      setState(() => _doseError = s.recipeDoseRange);
      return;
    }
    setState(() {
      _dose = parsed;
      _doseError = null;
      _targetError = null;
      if (!_targetFocus.hasFocus) {
        _setControllerText(_targetCtrl, _formatGrams(_target));
      }
    });
  }

  void _selectRatioPreset(double preset) {
    _unfocusAll();
    setState(() {
      _ratio = preset;
      _ratioError = null;
      _targetError = null;
      _setControllerText(_ratioCtrl, formatRatioNumber(_ratio));
      _setControllerText(_targetCtrl, _formatGrams(_target));
    });
  }

  void _stepRatio(double delta) {
    _unfocusAll();
    final next = (((_ratio + delta) * 100).roundToDouble() / 100)
        .clamp(_minRatio, _maxRatio)
        .toDouble();
    setState(() {
      _ratio = next;
      _ratioError = null;
      _targetError = null;
      _setControllerText(_ratioCtrl, formatRatioNumber(_ratio));
      _setControllerText(_targetCtrl, _formatGrams(_target));
    });
  }

  void _onRatioChanged(String raw) {
    final s = context.strings;
    final parsed = _parseInput(raw);
    if (raw.trim().isEmpty) {
      setState(() => _ratioError = s.recipeRatioRange);
      return;
    }
    if (parsed == null || parsed < _minRatio || parsed > _maxRatio) {
      setState(() => _ratioError = s.recipeRatioRange);
      return;
    }
    setState(() {
      _ratio = parsed;
      _ratioError = null;
      _targetError = null;
      if (!_targetFocus.hasFocus) {
        _setControllerText(_targetCtrl, _formatGrams(_target));
      }
    });
  }

  void _stepTarget(double delta) {
    _unfocusAll();
    final next = (((_target + delta) * 10).roundToDouble() / 10)
        .clamp(_minTarget, _maxTarget)
        .toDouble();
    setState(() {
      _ratio = (next / _dose).clamp(_minRatio, _maxRatio).toDouble();
      _ratioError = null;
      _targetError = null;
      _setControllerText(_targetCtrl, _formatGrams(_target));
      _setControllerText(_ratioCtrl, formatRatioNumber(_ratio));
    });
  }

  void _onTargetChanged(String raw) {
    final s = context.strings;
    if (_doseError != null) {
      setState(() => _targetError = s.recipeDoseRange);
      return;
    }
    final parsed = _parseInput(raw);
    if (raw.trim().isEmpty) {
      setState(() => _targetError = s.recipeYieldRange(_minTarget, _maxTarget));
      return;
    }
    if (parsed == null ||
        parsed < _minTarget - 1e-6 ||
        parsed > _maxTarget + 1e-6) {
      setState(() => _targetError = s.recipeYieldRange(_minTarget, _maxTarget));
      return;
    }
    setState(() {
      _ratio = (parsed / _dose).clamp(_minRatio, _maxRatio).toDouble();
      _ratioError = null;
      _targetError = null;
      if (!_ratioFocus.hasFocus) {
        _setControllerText(_ratioCtrl, formatRatioNumber(_ratio));
      }
    });
  }

  void _save() {
    final s = context.strings;
    final doseVal = _parseInput(_doseCtrl.text);
    final ratioVal = _parseInput(_ratioCtrl.text);
    final targetVal = _parseInput(_targetCtrl.text);

    String? doseErr;
    String? ratioErr;
    String? targetErr;

    if (doseVal == null || doseVal < _minDose || doseVal > _maxDose) {
      doseErr = s.recipeDoseRange;
    }
    if (ratioVal == null || ratioVal < _minRatio || ratioVal > _maxRatio) {
      ratioErr = s.recipeRatioRange;
    }
    if (doseErr == null) {
      final minT = doseVal! * _minRatio;
      final maxT = doseVal * _maxRatio;
      if (targetVal == null ||
          targetVal < minT - 1e-6 ||
          targetVal > maxT + 1e-6) {
        targetErr = s.recipeYieldRange(minT, maxT);
      }
    }

    if (doseErr != null || ratioErr != null || targetErr != null) {
      setState(() {
        _doseError = doseErr;
        _ratioError = ratioErr;
        _targetError = targetErr;
      });
      return;
    }

    final brew = context.read<BrewController>();
    brew.setDose(_dose);
    brew.setRatio(_ratio);
    Navigator.pop(context);
  }

  static final _decimalPattern = RegExp(r'^\d*[.,]?\d*$');
  static final _decimalFormatters = <TextInputFormatter>[
    TextInputFormatter.withFunction((oldValue, newValue) {
      return _decimalPattern.hasMatch(newValue.text) ? newValue : oldValue;
    }),
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom;
    final safeBottom = media.padding.bottom;
    final maxHeight = media.size.height * 0.9;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.bgSoft,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(top: BorderSide(color: AppColors.stroke)),
          ),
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
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.recipeTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.h2,
                            ),
                          ),
                          _CloseButton(onTap: () => Navigator.pop(context)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(s.recipeSubtitle, style: AppType.bodySoft),
                      const SizedBox(height: 20),
                      SectionLabel(s.doseTitle),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _StepButton(
                            key: const ValueKey('recipe-dose-minus'),
                            icon: LucideIcons.minus,
                            onTap: () => _stepDose(-_doseStep),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: _EditableNumberDisplay(
                                fieldKey: const ValueKey('recipe-dose-input'),
                                controller: _doseCtrl,
                                focusNode: _doseFocus,
                                suffix: 'g',
                                hasError: _doseError != null,
                                fontSize: 38,
                                inputFormatters: _decimalFormatters,
                                onChanged: _onDoseChanged,
                                onSubmitted: (_) => _unfocusAll(),
                              ),
                            ),
                          ),
                          _StepButton(
                            key: const ValueKey('recipe-dose-plus'),
                            icon: LucideIcons.plus,
                            onTap: () => _stepDose(_doseStep),
                          ),
                        ],
                      ),
                      if (_doseError != null) ...[
                        const SizedBox(height: 6),
                        Center(
                          child: Text(
                            _doseError!,
                            textAlign: TextAlign.center,
                            style: AppType.caption.copyWith(
                              color: AppColors.bad,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      SectionLabel(s.brewRatio),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (var i = 0; i < _ratios.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              child: _RatioPresetChip(
                                key: ValueKey(
                                  'recipe-ratio-preset-${_ratios[i].toStringAsFixed(1)}',
                                ),
                                label: '1:${_ratios[i].toStringAsFixed(1)}',
                                selected: (_ratio * 100).round() ==
                                    (_ratios[i] * 100).round(),
                                onTap: () => _selectRatioPreset(_ratios[i]),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      GlassCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        radius: 16,
                        borderColor: _ratioError != null
                            ? AppColors.bad.withValues(alpha: 0.7)
                            : _ratioFocus.hasFocus
                                ? AppColors.amber.withValues(alpha: 0.6)
                                : AppColors.stroke,
                        child: Row(
                          children: [
                            _StepButton(
                              key: const ValueKey('recipe-ratio-minus'),
                              icon: LucideIcons.minus,
                              size: 40,
                              onTap: () => _stepRatio(-_ratioStep),
                            ),
                            Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: _EditableNumberDisplay(
                                  fieldKey:
                                      const ValueKey('recipe-ratio-input'),
                                  controller: _ratioCtrl,
                                  focusNode: _ratioFocus,
                                  prefix: '1:',
                                  hintText: s.customRatioHint,
                                  hasError: _ratioError != null,
                                  fontSize: 24,
                                  inputFormatters: _decimalFormatters,
                                  onChanged: _onRatioChanged,
                                  onSubmitted: (_) => _unfocusAll(),
                                ),
                              ),
                            ),
                            _StepButton(
                              key: const ValueKey('recipe-ratio-plus'),
                              icon: LucideIcons.plus,
                              size: 40,
                              onTap: () => _stepRatio(_ratioStep),
                            ),
                          ],
                        ),
                      ),
                      if (_ratioError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _ratioError!,
                          style: AppType.caption.copyWith(
                            color: AppColors.bad,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      GlassCard(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        radius: 16,
                        borderColor: _targetError != null
                            ? AppColors.bad.withValues(alpha: 0.7)
                            : _targetFocus.hasFocus
                                ? AppColors.amber.withValues(alpha: 0.6)
                                : AppColors.stroke,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    s.targetYield,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.label,
                                  ),
                                ),
                                Icon(
                                  LucideIcons.target,
                                  size: 16,
                                  color: AppColors.amber.withValues(alpha: 0.9),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                _StepButton(
                                  key: const ValueKey('recipe-target-minus'),
                                  icon: LucideIcons.minus,
                                  size: 40,
                                  onTap: () => _stepTarget(-_targetStep),
                                ),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: _EditableNumberDisplay(
                                      fieldKey:
                                          const ValueKey('recipe-target-input'),
                                      controller: _targetCtrl,
                                      focusNode: _targetFocus,
                                      suffix: 'g',
                                      hasError: _targetError != null,
                                      fontSize: 28,
                                      inputFormatters: _decimalFormatters,
                                      onChanged: _onTargetChanged,
                                      onSubmitted: (_) => _unfocusAll(),
                                    ),
                                  ),
                                ),
                                _StepButton(
                                  key: const ValueKey('recipe-target-plus'),
                                  icon: LucideIcons.plus,
                                  size: 40,
                                  onTap: () => _stepTarget(_targetStep),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_targetError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _targetError!,
                          style: AppType.caption.copyWith(
                            color: AppColors.bad,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  22,
                  8,
                  22,
                  16 + (bottomInset > 0 ? 0 : safeBottom),
                ),
                child: GradientButton(
                  key: const ValueKey('recipe-save-btn'),
                  label: s.updateRecipe,
                  icon: LucideIcons.check,
                  onPressed: _save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RatioPresetChip extends StatelessWidget {
  const _RatioPresetChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: selected ? AppGradients.amber : null,
            color: selected ? null : AppColors.white06,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? Colors.transparent : AppColors.stroke,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                label,
                style: AppType.number.copyWith(
                  fontSize: 14.5,
                  color: selected
                      ? const Color(0xFF2A1908)
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EditableNumberDisplay extends StatelessWidget {
  const _EditableNumberDisplay({
    required this.fieldKey,
    required this.controller,
    required this.focusNode,
    required this.fontSize,
    required this.inputFormatters,
    required this.onChanged,
    required this.onSubmitted,
    this.prefix,
    this.suffix,
    this.hintText,
    this.hasError = false,
  });

  final Key fieldKey;
  final TextEditingController controller;
  final FocusNode focusNode;
  final double fontSize;
  final List<TextInputFormatter> inputFormatters;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final String? prefix;
  final String? suffix;
  final String? hintText;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (prefix != null)
          Text(
            prefix!,
            style: AppType.number.copyWith(
              fontSize: fontSize * 0.82,
              color: AppColors.textSecondary,
            ),
          ),
        Flexible(
          child: IntrinsicWidth(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 60),
              child: Semantics(
                label: hintText,
                child: TextField(
                key: fieldKey,
                controller: controller,
                focusNode: focusNode,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.done,
                inputFormatters: inputFormatters,
                textAlign: TextAlign.center,
                style: AppType.number.copyWith(
                  fontSize: fontSize,
                  color: hasError ? AppColors.bad : AppColors.cream,
                ),
                cursorColor: AppColors.amber,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  hintText: hintText == null ? null : '—',
                  hintStyle: AppType.number.copyWith(
                    fontSize: fontSize,
                    color: AppColors.textMuted,
                  ),
                  border: UnderlineInputBorder(
                    borderSide: BorderSide(
                      color: hasError
                          ? AppColors.bad.withValues(alpha: 0.8)
                          : AppColors.stroke,
                    ),
                  ),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(
                      color: hasError
                          ? AppColors.bad.withValues(alpha: 0.8)
                          : AppColors.white12,
                    ),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(
                      color: hasError ? AppColors.bad : AppColors.amber,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            ),
          ),
        ),
        if (suffix != null) ...[
          const SizedBox(width: 4),
          Text(
            suffix!,
            style: AppType.bodySoft.copyWith(fontSize: fontSize >= 34 ? 16 : 14),
          ),
        ],
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 48,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: icon == LucideIcons.minus ? 'Decrease' : 'Increase',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.white06,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.stroke),
          ),
          child: Icon(icon, size: size >= 44 ? 19 : 16, color: AppColors.cream),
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
            size: 17,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
