import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../l10n/localization.dart';
import '../state/brew_controller.dart';
import '../theme/app_theme.dart';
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
  late double _dose;
  late double _ratio;

  static const _ratios = [1.5, 2.0, 2.5, 3.0];

  @override
  void initState() {
    super.initState();
    final brew = context.read<BrewController>();
    _dose = brew.dose;
    _ratio = brew.ratio;
  }

  double get _target => _dose * _ratio;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(22, 10, 22, 18 + bottom),
      decoration: const BoxDecoration(
        color: AppColors.bgSoft,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        border: Border(top: BorderSide(color: AppColors.stroke)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.white24,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Row(
            children: [
              Text(s.recipeTitle, style: AppType.h2),
              const Spacer(),
              _CloseButton(onTap: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            s.recipeSubtitle,
            style: AppType.bodySoft,
          ),
          const SizedBox(height: 22),
          SectionLabel(s.doseTitle),
          const SizedBox(height: 8),
          Row(
            children: [
              _StepButton(
                icon: LucideIcons.minus,
                onTap: () => setState(() => _dose = (_dose - 0.5).clamp(8, 40)),
              ),
              Expanded(
                child: Center(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: _dose.toStringAsFixed(1),
                          style: AppType.number.copyWith(fontSize: 46),
                        ),
                        TextSpan(
                          text: ' g',
                          style: AppType.bodySoft.copyWith(fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _StepButton(
                icon: LucideIcons.plus,
                onTap: () => setState(() => _dose = (_dose + 0.5).clamp(8, 40)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionLabel(s.brewRatio),
          const SizedBox(height: 10),
          Row(
            children: _ratios.map((r) {
              final selected = (_ratio - r).abs() < 0.01;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _ratio = r),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: selected ? AppGradients.amber : null,
                        color: selected ? null : AppColors.white06,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? Colors.transparent
                              : AppColors.stroke,
                        ),
                      ),
                      child: Text(
                        '1:${r.toStringAsFixed(1)}',
                        style: AppType.number.copyWith(
                          fontSize: 15,
                          color: selected
                              ? const Color(0xFF2A1908)
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 22),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            radius: 16,
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.targetYield, style: AppType.label),
                    const SizedBox(height: 5),
                    Text(
                      '${_target.toStringAsFixed(1)} g',
                      style: AppType.number.copyWith(fontSize: 24),
                    ),
                  ],
                ),
                const Spacer(),
                Icon(
                  LucideIcons.target,
                  size: 22,
                  color: AppColors.amber.withValues(alpha: 0.9),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          GradientButton(
            label: s.updateRecipe,
            icon: LucideIcons.check,
            onPressed: () {
              final brew = context.read<BrewController>();
              brew.setDose(_dose);
              brew.setRatio(_ratio);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.white06,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.stroke),
        ),
        child: Icon(icon, size: 19, color: AppColors.cream),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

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
        child: const Icon(LucideIcons.x, size: 17, color: AppColors.textSecondary),
      ),
    );
  }
}
