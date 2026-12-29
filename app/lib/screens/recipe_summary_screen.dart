import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../l10n/localization.dart';
import '../models/recipe_models.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/gradient_button.dart';
import '../widgets/recipe/recipe_widgets.dart';

/// Displays an immutable [RecipeSession] snapshot with full ingredient,
/// target, tolerance, actual weight, difference, and status breakdown.
class RecipeSummaryScreen extends StatelessWidget {
  const RecipeSummaryScreen({
    super.key,
    required this.session,
    this.showDoneButton = true,
  });

  final RecipeSession session;
  final bool showDoneButton;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final dateText = DateFormat('yyyy-MM-dd').format(session.completedAt);
    final timeText = DateFormat('HH:mm:ss').format(session.completedAt);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackground(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    RecipeIconButton(
                      icon: LucideIcons.arrowLeft,
                      onTap: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.recipeSummaryTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.h3,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.good.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: AppColors.good.withValues(alpha: 0.34),
                        ),
                      ),
                      child: Text(
                        s.recipeSessionStatusLabel(session.status),
                        style: AppType.label.copyWith(
                          fontSize: 9.5,
                          color: AppColors.good,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                GlassCard(
                  padding: const EdgeInsets.all(18),
                  radius: 24,
                  borderColor: AppColors.amber.withValues(alpha: 0.24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              session.recipeName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.h2,
                            ),
                          ),
                          if (session.demo)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.amber.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AppColors.amber.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Text(
                                s.weighDemoBadge,
                                style: AppType.label.copyWith(
                                  fontSize: 9,
                                  color: AppColors.amberSoft,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$dateText · $timeText'
                        '${session.scaleName == null ? '' : ' · ${session.scaleName}'}',
                        style: AppType.caption.copyWith(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                      if (session.hasCoffeeSpec) ...[
                        const SizedBox(height: 12),
                        CoffeeSpecBanner(
                          coffeeDoseGrams: session.coffeeDoseGrams,
                          espressoYieldGrams: session.espressoYieldGrams,
                          compact: true,
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryStat(
                              label: s.recipeSummaryTotalWeight,
                              value: formatRecipeGrams(session.totalWeight),
                            ),
                          ),
                          Expanded(
                            child: _SummaryStat(
                              label: s.recipeSummarySteps,
                              value: '${session.ingredients.length}',
                            ),
                          ),
                          Expanded(
                            child: _SummaryStat(
                              label: s.recipeSummaryInRange,
                              value:
                                  '${session.withinOrExactCount}/${session.ingredients.length}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        s.recipeSummarySnapshotNote,
                        style: AppType.caption.copyWith(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SectionLabel(s.recipeBuilderIngredientsLabel),
                const SizedBox(height: 10),
                for (var i = 0; i < session.ingredients.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _SessionIngredientCard(
                      index: i,
                      item: session.ingredients[i],
                    ),
                  ),
                if (showDoneButton) ...[
                  const SizedBox(height: 12),
                  GradientButton(
                    label: s.recipeSummaryDone,
                    icon: LucideIcons.check,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({required this.label, required this.value});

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
          style: AppType.label.copyWith(fontSize: 9.5),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.number.copyWith(fontSize: 20),
        ),
      ],
    );
  }
}

class _SessionIngredientCard extends StatelessWidget {
  const _SessionIngredientCard({required this.index, required this.item});

  final int index;
  final RecipeSessionIngredient item;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final color = toleranceStatusColor(item.status);
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 18,
      borderColor: color.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${index + 1}. ${item.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ToleranceStatusBadge(status: item.status, compact: true),
            ],
          ),
          const SizedBox(height: 10),
          ToleranceRangeBar(
            targetWeight: item.targetWeight,
            minimumAllowed: item.minimumAllowed,
            maximumAllowed: item.maximumAllowed,
            actualWeight: item.actualWeight,
            status: item.status,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              _MiniMetric(s.weighLiveLabel, formatRecipeGrams(item.actualWeight)),
              _MiniMetric(s.weighTargetLabel, formatRecipeGrams(item.targetWeight)),
              _MiniMetric(s.weighDiffLabel, formatSignedGrams(item.difference)),
              _MiniMetric(
                s.weighBelowLabel,
                '−${formatRecipeGrams(item.allowedBelow)}',
              ),
              _MiniMetric(
                s.weighAboveLabel,
                '+${formatRecipeGrams(item.allowedAbove)}',
              ),
              _MiniMetric(
                s.weighMinLabel,
                formatRecipeGrams(item.minimumAllowed),
              ),
              _MiniMetric(
                s.weighMaxLabel,
                formatRecipeGrams(item.maximumAllowed),
              ),
            ],
          ),
          if (item.wasEdited && item.originalActualWeight != null) ...[
            const SizedBox(height: 8),
            Text(
              '${s.recipeSummaryRevised} (×${item.revisionCount}) · '
              '${s.recipeSummaryOriginalWas(item.originalActualWeight!)}',
              style: AppType.caption.copyWith(
                fontSize: 10.5,
                color: AppColors.amberSoft,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppType.label.copyWith(fontSize: 8.5)),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppType.mono.copyWith(
            fontSize: 12.5,
            color: AppColors.cream,
          ),
        ),
      ],
    );
  }
}
