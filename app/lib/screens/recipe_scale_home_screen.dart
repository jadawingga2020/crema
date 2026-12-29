import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../l10n/localization.dart';
import '../models/recipe_models.dart';
import '../services/ble/scale_controller.dart';
import '../services/ble/scale_ownership.dart';
import '../services/recipe_repository.dart';
import '../state/recipe_weighing_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/connection_chip.dart';
import '../widgets/glass_card.dart';
import '../widgets/gradient_button.dart';
import '../widgets/recipe/recipe_widgets.dart';
import 'connect_sheet.dart';
import 'recipe_builder_screen.dart';
import 'recipe_history_screen.dart';
import 'recipe_weighing_screen.dart';

/// Main hub tab for CREMA Recipe Scale Mode.
///
/// Shows ONLY recipes created by the user (zero forced presets or defaults).
class RecipeScaleHomeScreen extends StatelessWidget {
  const RecipeScaleHomeScreen({super.key});

  Future<void> _startRecipe(BuildContext context, DrinkRecipe recipe) async {
    final s = context.strings;
    final ctrl = context.read<RecipeWeighingController>();
    final result = ctrl.startSession(recipe);
    switch (result) {
      case StartSessionResult.started:
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const RecipeWeighingScreen()),
        );
      case StartSessionResult.invalidRecipe:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.recipeScaleIncompleteWarning)),
        );
      case StartSessionResult.scaleDisconnected:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.recipeScaleConnectFirst)),
        );
        if (context.mounted) await showConnectSheet(context);
      case StartSessionResult.ownedByEspresso:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.recipeScaleOwnedByEspresso)),
        );
    }
  }

  Future<void> _deleteRecipe(BuildContext context, DrinkRecipe recipe) async {
    final s = context.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(s.recipeScaleDeleteTitle, style: AppType.h3),
        content: Text(
          s.recipeScaleDeleteBody(recipe.name),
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
              s.recipeScaleDelete,
              style: AppType.body.copyWith(color: AppColors.bad),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<RecipeRepository>().deleteRecipe(recipe.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.recipeBuilderDeleted)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final repo = context.watch<RecipeRepository>();
    final scale = context.watch<ScaleController>();
    final ownership = context.watch<ScaleOwnershipCoordinator>();
    final recipes = repo.recipes;
    final ownedByEspresso = ownership.isOwnedByEspresso;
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          s.recipeScaleTitle,
                          style: AppType.h1.copyWith(fontSize: 32),
                        ),
                      ),
                      const SizedBox(width: 8),
                      RecipeIconButton(
                        key: const ValueKey('recipe-history-btn'),
                        icon: LucideIcons.history,
                        tooltip: s.recipeScaleHistory,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RecipeHistoryScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(s.recipeScaleSubtitle, style: AppType.bodySoft),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ConnectionChip(
                        status: scale.status,
                        name: scale.deviceName,
                        onTap: () => showConnectSheet(context),
                      ),
                      TextButton.icon(
                        key: const ValueKey('recipe-new-btn'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RecipeBuilderScreen(),
                          ),
                        ),
                        icon: const Icon(
                          LucideIcons.plus,
                          size: 16,
                          color: AppColors.amberSoft,
                        ),
                        label: Text(
                          s.recipeScaleNew,
                          style: AppType.body.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.amberSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (ownedByEspresso) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.warn.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.warn.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.lock,
                            size: 16,
                            color: AppColors.warn,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              s.recipeScaleOwnedByEspresso,
                              style: AppType.caption.copyWith(
                                fontSize: 11.5,
                                color: AppColors.warn,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
          if (recipes.isEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, bottomPad),
              sliver: SliverToBoxAdapter(
                child: GlassCard(
                  padding: const EdgeInsets.fromLTRB(22, 34, 22, 28),
                  radius: 24,
                  child: Column(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: AppColors.amber.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.amber.withValues(alpha: 0.3),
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
                        s.recipeScaleEmptyTitle,
                        style: AppType.h3,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        s.recipeScaleEmptyBody,
                        style: AppType.bodySoft,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 22),
                      GradientButton(
                        key: const ValueKey('recipe-empty-create-btn'),
                        label: s.recipeScaleNew,
                        icon: LucideIcons.plus,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RecipeBuilderScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad),
              sliver: SliverList.builder(
                itemCount: recipes.length,
                itemBuilder: (context, index) {
                  final recipe = recipes[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _RecipeTemplateCard(
                      recipe: recipe,
                      blocked: ownedByEspresso,
                      onStart: () => _startRecipe(context, recipe),
                      onEdit: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              RecipeBuilderScreen(existingRecipe: recipe),
                        ),
                      ),
                      onDuplicate: () async {
                        await repo.duplicateRecipe(
                          recipe.id,
                          suffix: s.recipeScaleCopySuffix,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(s.recipeBuilderDuplicated)),
                          );
                        }
                      },
                      onDelete: () => _deleteRecipe(context, recipe),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _RecipeTemplateCard extends StatelessWidget {
  const _RecipeTemplateCard({
    required this.recipe,
    required this.blocked,
    required this.onStart,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final DrinkRecipe recipe;
  final bool blocked;
  final VoidCallback onStart;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ready = recipe.isReadyToWeigh;

    return GlassCard(
      padding: const EdgeInsets.all(15),
      radius: 20,
      borderColor: ready
          ? AppColors.stroke
          : AppColors.warn.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${s.recipeScaleIngredientCount(recipe.ingredients.length)} · '
                      '${formatRecipeGrams(recipe.totalTargetWeight)}',
                      style: AppType.caption.copyWith(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: (ready ? AppColors.good : AppColors.warn)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  ready
                      ? s.recipeScaleReadyBadge
                      : s.recipeScaleIncompleteBadge,
                  style: AppType.label.copyWith(
                    fontSize: 9.5,
                    color: ready ? AppColors.good : AppColors.warn,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(
                  LucideIcons.ellipsisVertical,
                  size: 17,
                  color: AppColors.textMuted,
                ),
                color: AppColors.surfaceHigh,
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      onEdit();
                    case 'duplicate':
                      onDuplicate();
                    case 'delete':
                      onDelete();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text(s.recipeScaleEdit, style: AppType.body),
                  ),
                  PopupMenuItem(
                    value: 'duplicate',
                    child: Text(s.recipeScaleDuplicate, style: AppType.body),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      s.recipeScaleDelete,
                      style: AppType.body.copyWith(color: AppColors.bad),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (recipe.hasCoffeeSpec) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: CoffeeSpecBanner(
                coffeeDoseGrams: recipe.coffeeDoseGrams,
                espressoYieldGrams: recipe.espressoYieldGrams,
                compact: true,
              ),
            ),
          ],
          if (recipe.ingredients.isNotEmpty) ...[
            const SizedBox(height: 10),
            Builder(
              builder: (_) {
                final ordered = recipe.orderedIngredients;
                final preview = ordered.take(4).toList();
                return Wrap(
                  spacing: 5,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (var i = 0; i < preview.length; i++) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white06,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${i + 1}. ${preview[i].name} '
                          '${preview[i].targetWeight == null ? '—' : formatRecipeGrams(preview[i].targetWeight!)}',
                          style: AppType.caption.copyWith(
                            fontSize: 10.5,
                            color: AppColors.textSecondary,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                      if (i < preview.length - 1 || ordered.length > 4)
                        const Icon(
                          LucideIcons.arrowRight,
                          size: 11,
                          color: AppColors.textMuted,
                        ),
                    ],
                    if (ordered.length > 4)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white06,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '+${ordered.length - 4}',
                          style: AppType.caption.copyWith(
                            fontSize: 10.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GhostButton(
                  label: s.recipeScaleEdit,
                  icon: LucideIcons.pencil,
                  height: 44,
                  onPressed: onEdit,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: GradientButton(
                  label: s.recipeScaleStartWeighing,
                  icon: LucideIcons.play,
                  height: 44,
                  onPressed: (ready && !blocked) ? onStart : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
