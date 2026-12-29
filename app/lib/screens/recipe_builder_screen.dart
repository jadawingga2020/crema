import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../analysis/tolerance_engine.dart';
import '../l10n/localization.dart';
import '../models/recipe_models.dart';
import '../services/recipe_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/gradient_button.dart';
import '../widgets/recipe/recipe_widgets.dart';

/// Create or edit a user-defined [DrinkRecipe] template.
///
/// IMPORTANT: No default tolerances or preset ingredients are ever injected.
/// Every ingredient starts with empty target / allowed-below / allowed-above
/// fields until the user explicitly enters them.
class RecipeBuilderScreen extends StatefulWidget {
  const RecipeBuilderScreen({super.key, this.existingRecipe});

  final DrinkRecipe? existingRecipe;

  @override
  State<RecipeBuilderScreen> createState() => _RecipeBuilderScreenState();
}

class _RecipeBuilderScreenState extends State<RecipeBuilderScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _doseController;
  late final TextEditingController _yieldController;
  late List<RecipeIngredient> _ingredients;
  String? _nameError;
  String? _doseError;
  String? _yieldError;
  bool _showCoffeeNote = false;
  bool _saving = false;

  bool get _isEditing => widget.existingRecipe != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.existingRecipe?.name ?? '',
    );
    _doseController = TextEditingController(
      text: widget.existingRecipe?.coffeeDoseGrams == null
          ? ''
          : _formatOptionalInput(widget.existingRecipe!.coffeeDoseGrams!),
    );
    _yieldController = TextEditingController(
      text: widget.existingRecipe?.espressoYieldGrams == null
          ? ''
          : _formatOptionalInput(widget.existingRecipe!.espressoYieldGrams!),
    );
    _showCoffeeNote = widget.existingRecipe?.hasCoffeeSpec ?? false;
    _ingredients = widget.existingRecipe == null
        ? []
        : widget.existingRecipe!.orderedIngredients
            .map((e) => e.copyWith())
            .toList();
  }

  static String _formatOptionalInput(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toString();
  }

  double? _parseOptionalGrams(String text) {
    final normalized = text.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _doseController.dispose();
    _yieldController.dispose();
    super.dispose();
  }

  void _syncOrders() {
    for (var i = 0; i < _ingredients.length; i++) {
      _ingredients[i] = _ingredients[i].copyWith(order: i);
    }
  }

  Future<void> _openIngredientEditor({
    int? index,
    String? initialName,
    double? initialTarget,
  }) async {
    final existing = index == null ? null : _ingredients[index];
    final result = await showModalBottomSheet<RecipeIngredient?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (_) => _IngredientEditorSheet(
        existing: existing,
        initialName: initialName,
        initialTarget: initialTarget,
        nextOrder: index ?? _ingredients.length,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (index == null) {
        _ingredients.add(result);
      } else {
        _ingredients[index] = result;
      }
      _syncOrders();
    });
  }

  void _removeIngredient(int index) {
    setState(() {
      _ingredients.removeAt(index);
      _syncOrders();
    });
  }

  void _moveIngredient(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _ingredients.length) return;
    setState(() {
      final item = _ingredients.removeAt(index);
      _ingredients.insert(target, item);
      _syncOrders();
    });
  }

  Future<void> _save() async {
    final s = context.strings;
    final name = _nameController.text.trim();
    final doseRaw = _doseController.text.trim();
    final yieldRaw = _yieldController.text.trim();
    final dose = _parseOptionalGrams(doseRaw);
    final yieldG = _parseOptionalGrams(yieldRaw);

    String? nameErr;
    String? doseErr;
    String? yieldErr;
    if (name.isEmpty) {
      nameErr = s.recipeBuilderNameRequired;
    }
    if (doseRaw.isNotEmpty && (dose == null || !dose.isFinite || dose <= 0)) {
      doseErr = s.coffeeSpecDoseInvalid;
    }
    if (yieldRaw.isNotEmpty &&
        (yieldG == null || !yieldG.isFinite || yieldG <= 0)) {
      yieldErr = s.coffeeSpecYieldInvalid;
    }
    if (nameErr != null || doseErr != null || yieldErr != null) {
      setState(() {
        _nameError = nameErr;
        _doseError = doseErr;
        _yieldError = yieldErr;
        if (doseErr != null || yieldErr != null) {
          _showCoffeeNote = true;
        }
      });
      return;
    }
    setState(() {
      _nameError = null;
      _doseError = null;
      _yieldError = null;
      _saving = true;
    });
    _syncOrders();
    final repo = context.read<RecipeRepository>();
    try {
      if (_isEditing) {
        await repo.updateRecipe(
          widget.existingRecipe!.copyWith(
            name: name,
            ingredients: _ingredients,
            coffeeDoseGrams: dose,
            espressoYieldGrams: yieldG,
          ),
        );
      } else {
        await repo.createRecipe(
          name: name,
          ingredients: _ingredients,
          coffeeDoseGrams: dose,
          espressoYieldGrams: yieldG,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.recipeBuilderSaved)),
      );
      Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _duplicate() async {
    final existing = widget.existingRecipe;
    if (existing == null) return;
    final s = context.strings;
    final repo = context.read<RecipeRepository>();
    await repo.duplicateRecipe(existing.id, suffix: s.recipeScaleCopySuffix);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.recipeBuilderDuplicated)),
    );
  }

  Future<void> _delete() async {
    final existing = widget.existingRecipe;
    if (existing == null) return;
    final s = context.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(s.recipeScaleDeleteTitle, style: AppType.h3),
        content: Text(
          s.recipeScaleDeleteBody(existing.name),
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
    if (confirmed != true || !mounted) return;
    await context.read<RecipeRepository>().deleteRecipe(existing.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.recipeBuilderDeleted)),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final totalTarget = _ingredients.fold<double>(
      0.0,
      (sum, item) => sum + (item.targetWeight ?? 0.0),
    );
    final hasIncomplete = _ingredients.any((i) => !i.isValid);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                child: Row(
                  children: [
                    RecipeIconButton(
                      icon: LucideIcons.arrowLeft,
                      onTap: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _isEditing
                            ? s.recipeBuilderEditTitle
                            : s.recipeBuilderCreateTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.h3,
                      ),
                    ),
                    if (_isEditing) ...[
                      RecipeIconButton(
                        key: const ValueKey('builder-duplicate-btn'),
                        icon: LucideIcons.copy,
                        tooltip: s.recipeScaleDuplicate,
                        onTap: _duplicate,
                      ),
                      const SizedBox(width: 8),
                      RecipeIconButton(
                        key: const ValueKey('builder-delete-btn'),
                        icon: LucideIcons.trash2,
                        color: AppColors.bad,
                        tooltip: s.recipeScaleDelete,
                        onTap: _delete,
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionLabel(s.recipeBuilderNameLabel),
                      const SizedBox(height: 8),
                      TextField(
                        key: const ValueKey('builder-recipe-name'),
                        controller: _nameController,
                        style: AppType.body.copyWith(fontSize: 15.5),
                        textInputAction: TextInputAction.done,
                        onChanged: (_) {
                          if (_nameError != null) {
                            setState(() => _nameError = null);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: s.recipeBuilderNameHint,
                          hintStyle: AppType.bodySoft,
                          errorText: _nameError,
                          filled: true,
                          fillColor: AppColors.white06,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: AppColors.stroke,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: AppColors.stroke,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: AppColors.amber,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SectionLabel(
                        s.recipeBuilderIngredientsLabel,
                        trailing: _ingredients.isEmpty
                            ? null
                            : Text(
                                '${_ingredients.length} · ${formatRecipeGrams(totalTarget)}',
                                style: AppType.caption.copyWith(
                                  fontSize: 11,
                                  color: AppColors.amberSoft,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                      ),
                      if (_ingredients.length > 1) ...[
                        const SizedBox(height: 4),
                        Text(
                          s.recipeBuilderReorderHint,
                          style: AppType.caption.copyWith(
                            fontSize: 10.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      if (_ingredients.isEmpty)
                        GlassCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 26,
                          ),
                          radius: 20,
                          child: Column(
                            children: [
                              const Icon(
                                LucideIcons.scale,
                                size: 26,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                s.recipeBuilderNoIngredients,
                                textAlign: TextAlign.center,
                                style: AppType.bodySoft,
                              ),
                            ],
                          ),
                        )
                      else
                        ReorderableListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          buildDefaultDragHandles: false,
                          itemCount: _ingredients.length,
                          onReorder: (oldIndex, newIndex) {
                            setState(() {
                              if (newIndex > oldIndex) newIndex--;
                              final item = _ingredients.removeAt(oldIndex);
                              _ingredients.insert(newIndex, item);
                              _syncOrders();
                            });
                          },
                          itemBuilder: (context, index) {
                            final item = _ingredients[index];
                            final errors =
                                ToleranceEngine.validateIngredient(item);
                            final valid = errors.isEmpty;
                            return Padding(
                              key: ValueKey('builder-ing-${item.id}'),
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _IngredientCard(
                                index: index,
                                total: _ingredients.length,
                                ingredient: item,
                                valid: valid,
                                onEdit: () =>
                                    _openIngredientEditor(index: index),
                                onRemove: () => _removeIngredient(index),
                                onMoveUp: () => _moveIngredient(index, -1),
                                onMoveDown: () => _moveIngredient(index, 1),
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            s.recipeQuickAddLabel,
                            style: AppType.label.copyWith(fontSize: 9.5),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: Row(
                                children: [
                                  for (final quickName
                                      in s.recipeQuickAddNames)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: ActionChip(
                                        key: ValueKey(
                                          'builder-quick-add-$quickName',
                                        ),
                                        label: Text(
                                          '+ $quickName',
                                          style: AppType.caption.copyWith(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.amberSoft,
                                          ),
                                        ),
                                        backgroundColor: AppColors.white06,
                                        side: const BorderSide(
                                          color: AppColors.stroke,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => _openIngredientEditor(
                                          initialName: quickName,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      GhostButton(
                        key: const ValueKey('builder-add-ingredient'),
                        label: s.recipeBuilderAddIngredient,
                        icon: LucideIcons.plus,
                        onPressed: () => _openIngredientEditor(),
                      ),
                      const SizedBox(height: 12),
                      GlassCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        radius: 16,
                        borderColor: AppColors.amber.withValues(alpha: 0.22),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.info,
                              size: 16,
                              color: AppColors.amberSoft,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                s.recipeBuilderNoDefaultNote,
                                style: AppType.caption.copyWith(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      InkWell(
                        key: const ValueKey('builder-coffee-note-toggle'),
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(
                          () => _showCoffeeNote = !_showCoffeeNote,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.coffee,
                                size: 14,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  s.coffeeSpecSectionLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppType.label,
                                ),
                              ),
                              Icon(
                                _showCoffeeNote
                                    ? LucideIcons.chevronUp
                                    : LucideIcons.chevronDown,
                                size: 16,
                                color: AppColors.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_showCoffeeNote) ...[
                        const SizedBox(height: 6),
                        _CoffeeSpecCard(
                          doseController: _doseController,
                          yieldController: _yieldController,
                          doseError: _doseError,
                          yieldError: _yieldError,
                          onChanged: () => setState(() {
                            _doseError = null;
                            _yieldError = null;
                          }),
                          onAddYieldStep: () {
                            final yieldG = _parseOptionalGrams(
                              _yieldController.text,
                            );
                            if (yieldG == null ||
                                !yieldG.isFinite ||
                                yieldG <= 0) {
                              return;
                            }
                            _openIngredientEditor(
                              initialName: s.coffeeSpecStepName,
                              initialTarget: yieldG,
                            );
                          },
                          canAddYieldStep: () {
                            final yieldG = _parseOptionalGrams(
                              _yieldController.text,
                            );
                            return yieldG != null &&
                                yieldG.isFinite &&
                                yieldG > 0;
                          }(),
                          ratio: () {
                            final d = _parseOptionalGrams(_doseController.text);
                            final y =
                                _parseOptionalGrams(_yieldController.text);
                            if (d == null || y == null || d <= 0 || y <= 0) {
                              return null;
                            }
                            return y / d;
                          }(),
                        ),
                      ],
                      if (hasIncomplete) ...[
                        const SizedBox(height: 12),
                        Text(
                          s.recipeScaleIncompleteWarning,
                          style: AppType.caption.copyWith(
                            fontSize: 11.5,
                            color: AppColors.warn,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 14 + bottom),
                decoration: const BoxDecoration(
                  color: AppColors.bgSoft,
                  border: Border(top: BorderSide(color: AppColors.strokeSoft)),
                ),
                child: GradientButton(
                  key: const ValueKey('builder-save-btn'),
                  label: s.recipeBuilderSave,
                  icon: LucideIcons.check,
                  onPressed: _saving ? null : _save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IngredientCard extends StatelessWidget {
  const _IngredientCard({
    required this.index,
    required this.total,
    required this.ingredient,
    required this.valid,
    required this.onEdit,
    required this.onRemove,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final int index;
  final int total;
  final RecipeIngredient ingredient;
  final bool valid;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final min = ingredient.minimumAllowed;
    final max = ingredient.maximumAllowed;

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      radius: 18,
      borderColor: valid
          ? AppColors.stroke
          : AppColors.warn.withValues(alpha: 0.45),
      onTap: onEdit,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Icon(
                LucideIcons.gripVertical,
                size: 18,
                color: AppColors.textMuted,
              ),
            ),
          ),
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: valid
                  ? AppColors.amber.withValues(alpha: 0.14)
                  : AppColors.warn.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${index + 1}',
              style: AppType.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: valid ? AppColors.amberSoft : AppColors.warn,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ingredient.name.isEmpty ? '—' : ingredient.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 3),
                if (valid && min != null && max != null)
                  Text(
                    '${formatRecipeGrams(ingredient.targetWeight!)}  '
                    '(−${ingredient.allowedBelow!.toStringAsFixed(1)} / '
                    '+${ingredient.allowedAbove!.toStringAsFixed(1)}) · '
                    '${formatRecipeGrams(min)}–${formatRecipeGrams(max)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  )
                else
                  Text(
                    s.recipeScaleIncompleteBadge,
                    style: AppType.caption.copyWith(
                      fontSize: 11,
                      color: AppColors.warn,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          if (total > 1) ...[
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: index > 0 ? onMoveUp : null,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      LucideIcons.chevronUp,
                      size: 16,
                      color: index > 0
                          ? AppColors.textSecondary
                          : AppColors.textMuted.withValues(alpha: 0.3),
                    ),
                  ),
                ),
                InkWell(
                  onTap: index < total - 1 ? onMoveDown : null,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      LucideIcons.chevronDown,
                      size: 16,
                      color: index < total - 1
                          ? AppColors.textSecondary
                          : AppColors.textMuted.withValues(alpha: 0.3),
                    ),
                  ),
                ),
              ],
            ),
          ],
          IconButton(
            onPressed: onRemove,
            icon: const Icon(
              LucideIcons.trash2,
              size: 16,
              color: AppColors.bad,
            ),
            visualDensity: VisualDensity.compact,
            tooltip: s.ingredientRemove,
          ),
        ],
      ),
    );
  }
}

class _CoffeeSpecCard extends StatelessWidget {
  const _CoffeeSpecCard({
    required this.doseController,
    required this.yieldController,
    required this.onChanged,
    required this.onAddYieldStep,
    required this.canAddYieldStep,
    this.doseError,
    this.yieldError,
    this.ratio,
  });

  final TextEditingController doseController;
  final TextEditingController yieldController;
  final VoidCallback onChanged;
  final VoidCallback onAddYieldStep;
  final bool canAddYieldStep;
  final String? doseError;
  final String? yieldError;
  final double? ratio;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 18,
      borderColor: AppColors.amber.withValues(alpha: 0.22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.coffee,
                size: 16,
                color: AppColors.amberSoft,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.coffeeSpecHelper,
                  style: AppType.caption.copyWith(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.coffeeSpecDoseLabel.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label,
                ),
                const SizedBox(height: 6),
                    TextField(
                      key: const ValueKey('builder-coffee-dose'),
                      controller: doseController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d*'),
                        ),
                      ],
                      style: AppType.mono.copyWith(fontSize: 15.5),
                      onChanged: (_) => onChanged(),
                      decoration: _specInputDecoration(
                        s.coffeeSpecDoseHint,
                        doseError,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.coffeeSpecYieldLabel.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label,
                ),
                const SizedBox(height: 6),
                    TextField(
                      key: const ValueKey('builder-espresso-yield'),
                      controller: yieldController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d*'),
                        ),
                      ],
                      style: AppType.mono.copyWith(fontSize: 15.5),
                      onChanged: (_) => onChanged(),
                      decoration: _specInputDecoration(
                        s.coffeeSpecYieldHint,
                        yieldError,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (ratio != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Text(
                    s.coffeeSpecRatioLabel,
                    style: AppType.label.copyWith(
                      fontSize: 9.5,
                      color: AppColors.amberSoft,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '1:${ratio!.toStringAsFixed(1)}',
                    key: const ValueKey('builder-brew-ratio'),
                    style: AppType.mono.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.amberSoft,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (canAddYieldStep) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('builder-add-yield-step'),
                onPressed: onAddYieldStep,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  backgroundColor: AppColors.white06,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: AppColors.stroke),
                  ),
                ),
                icon: const Icon(
                  LucideIcons.plus,
                  size: 14,
                  color: AppColors.amberSoft,
                ),
                label: Text(
                  s.coffeeSpecUseAsStep,
                  style: AppType.caption.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.amberSoft,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _specInputDecoration(String hint, String? errorText) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppType.bodySoft.copyWith(color: AppColors.textMuted),
      errorText: errorText,
      filled: true,
      fillColor: AppColors.white06,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.stroke),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.amber),
      ),
    );
  }
}

class _IngredientEditorSheet extends StatefulWidget {
  const _IngredientEditorSheet({
    required this.nextOrder,
    this.existing,
    this.initialName,
    this.initialTarget,
  });

  final RecipeIngredient? existing;
  final int nextOrder;
  final String? initialName;
  final double? initialTarget;

  @override
  State<_IngredientEditorSheet> createState() => _IngredientEditorSheetState();
}

class _IngredientEditorSheetState extends State<_IngredientEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _target;
  late final TextEditingController _below;
  late final TextEditingController _above;
  List<ToleranceValidationError> _errors = const [];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? widget.initialName ?? '');
    final targetVal = e?.targetWeight ?? widget.initialTarget;
    _target = TextEditingController(
      text: targetVal == null ? '' : _formatInput(targetVal),
    );
    // Explicitly NEVER pre-fill any default tolerance!
    _below = TextEditingController(
      text: e?.allowedBelow == null ? '' : _formatInput(e!.allowedBelow!),
    );
    _above = TextEditingController(
      text: e?.allowedAbove == null ? '' : _formatInput(e!.allowedAbove!),
    );
  }

  static String _formatInput(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toString();
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _below.dispose();
    _above.dispose();
    super.dispose();
  }

  double? _parse(String text) {
    final normalized = text.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  RecipeIngredient _buildDraft() {
    return RecipeIngredient(
      id: widget.existing?.id ?? generateRecipeId('ing'),
      name: _name.text.trim(),
      order: widget.existing?.order ?? widget.nextOrder,
      targetWeight: _parse(_target.text),
      allowedBelow: _parse(_below.text),
      allowedAbove: _parse(_above.text),
    );
  }

  void _save() {
    final draft = _buildDraft();
    final errors = ToleranceEngine.validateIngredient(draft);
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    Navigator.pop(context, draft);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final draft = _buildDraft();
    final previewErrors = ToleranceEngine.validateValues(
      targetWeight: draft.targetWeight,
      allowedBelow: draft.allowedBelow,
      allowedAbove: draft.allowedAbove,
    );
    final previewValid = previewErrors.isEmpty &&
        draft.targetWeight != null &&
        draft.allowedBelow != null &&
        draft.allowedAbove != null;
    final minPreview = previewValid
        ? ToleranceEngine.minimumAllowed(
            targetWeight: draft.targetWeight!,
            allowedBelow: draft.allowedBelow!,
          )
        : null;
    final maxPreview = previewValid
        ? ToleranceEngine.maximumAllowed(
            targetWeight: draft.targetWeight!,
            allowedAbove: draft.allowedAbove!,
          )
        : null;

    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottom),
        decoration: const BoxDecoration(
          color: AppColors.bgSoft,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: AppColors.stroke)),
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? s.ingredientEditorNewTitle
                          : s.ingredientEditorEditTitle,
                      style: AppType.h3,
                    ),
                  ),
                  RecipeIconButton(
                    icon: LucideIcons.x,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SectionLabel(s.ingredientNameLabel),
              const SizedBox(height: 6),
              TextField(
                key: const ValueKey('ing-name-field'),
                controller: _name,
                style: AppType.body,
                onChanged: (_) => setState(() => _errors = const []),
                decoration: _inputDecoration(s.ingredientNameHint),
              ),
              const SizedBox(height: 14),
              SectionLabel(s.ingredientTargetLabel),
              const SizedBox(height: 6),
              TextField(
                key: const ValueKey('ing-target-field'),
                controller: _target,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
                style: AppType.mono.copyWith(fontSize: 16),
                onChanged: (_) => setState(() => _errors = const []),
                decoration: _inputDecoration('e.g. 150'),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionLabel(s.ingredientBelowLabel),
                        const SizedBox(height: 6),
                        TextField(
                          key: const ValueKey('ing-below-field'),
                          controller: _below,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*'),
                            ),
                          ],
                          style: AppType.mono.copyWith(fontSize: 16),
                          onChanged: (_) => setState(() => _errors = const []),
                          decoration: _inputDecoration('g'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionLabel(s.ingredientAboveLabel),
                        const SizedBox(height: 6),
                        TextField(
                          key: const ValueKey('ing-above-field'),
                          controller: _above,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*'),
                            ),
                          ],
                          style: AppType.mono.copyWith(fontSize: 16),
                          onChanged: (_) => setState(() => _errors = const []),
                          decoration: _inputDecoration('g'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GlassCard(
                padding: const EdgeInsets.all(14),
                radius: 16,
                borderColor: previewValid
                    ? AppColors.good.withValues(alpha: 0.3)
                    : AppColors.stroke,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionLabel(s.ingredientRangePreview),
                    const SizedBox(height: 6),
                    if (previewValid &&
                        minPreview != null &&
                        maxPreview != null)
                      Text(
                        '${formatRecipeGrams(minPreview)} – ${formatRecipeGrams(maxPreview)}',
                        style: AppType.number.copyWith(
                          fontSize: 22,
                          color: AppColors.good,
                        ),
                      )
                    else
                      Text(
                        s.ingredientRangeIncomplete,
                        style: AppType.caption.copyWith(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              if (_errors.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final err in _errors)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          LucideIcons.circleAlert,
                          size: 14,
                          color: AppColors.bad,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            s.toleranceErrorText(err),
                            style: AppType.caption.copyWith(
                              fontSize: 11.5,
                              color: AppColors.bad,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 18),
              GradientButton(
                key: const ValueKey('ing-save-btn'),
                label: s.ingredientSave,
                icon: LucideIcons.check,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppType.bodySoft.copyWith(color: AppColors.textMuted),
      filled: true,
      fillColor: AppColors.white06,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.stroke),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.amber),
      ),
    );
  }
}
