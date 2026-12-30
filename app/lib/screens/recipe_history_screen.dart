import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../l10n/localization.dart';
import '../models/recipe_models.dart';
import '../services/recipe_repository.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/app_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/recipe/recipe_widgets.dart';
import 'recipe_summary_screen.dart';

/// Displays past immutable [RecipeSession] records.
class RecipeHistoryScreen extends StatefulWidget {
  const RecipeHistoryScreen({super.key});

  @override
  State<RecipeHistoryScreen> createState() => _RecipeHistoryScreenState();
}

class _RecipeHistoryScreenState extends State<RecipeHistoryScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _deleteSession(
    BuildContext context,
    RecipeRepository repo,
    RecipeSession session,
  ) async {
    final s = context.strings;
    await repo.deleteSession(session.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(s.recipeHistoryDeleted),
          action: SnackBarAction(
            label: s.historyUndo,
            textColor: AppColors.amberSoft,
            onPressed: () => repo.restoreSession(session),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final repo = context.watch<RecipeRepository>();
    final q = _query.trim().toLowerCase();
    final filtered = repo.sessions.where((session) {
      if (q.isEmpty) return true;
      return session.recipeName.toLowerCase().contains(q) ||
          session.ingredients.any((i) => i.name.toLowerCase().contains(q));
    }).toList();
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: [
                    RecipeIconButton(
                      icon: LucideIcons.arrowLeft,
                      onTap: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.recipeHistoryTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.h3,
                      ),
                    ),
                    Text(
                      q.isEmpty
                          ? '${repo.sessions.length}'
                          : '${filtered.length}/${repo.sessions.length}',
                      style: AppType.caption.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (repo.sessions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: TextField(
                    controller: _search,
                    style: AppType.body,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: s.recipeHistorySearchHint,
                      hintStyle: AppType.bodySoft,
                      prefixIcon: const Icon(
                        LucideIcons.search,
                        size: 16,
                        color: AppColors.textMuted,
                      ),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(
                                LucideIcons.x,
                                size: 15,
                                color: AppColors.textMuted,
                              ),
                            ),
                      filled: true,
                      fillColor: AppColors.white06,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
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
                    ),
                  ),
                ),
              Expanded(
                child: repo.sessions.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                LucideIcons.history,
                                size: 32,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                s.recipeHistoryEmptyTitle,
                                style: AppType.h3,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                s.recipeHistoryEmptyBody,
                                style: AppType.bodySoft,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    LucideIcons.search,
                                    size: 28,
                                    color: AppColors.textMuted,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    s.recipeHistorySearchEmpty,
                                    style: AppType.bodySoft,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  TextButton(
                                    onPressed: () {
                                      _search.clear();
                                      setState(() => _query = '');
                                    },
                                    child: Text(
                                      s.recipeHistoryClearSearch,
                                      style: AppType.body.copyWith(
                                        color: AppColors.amberSoft,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + bottom),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final session = filtered[index];
                          final allOk = session.outOfRangeCount == 0;
                          final dateStr = formatShotDate(
                            session.completedAt,
                            language: context.appLanguage,
                          );
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Dismissible(
                              key: ValueKey('rsess-${session.id}'),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                decoration: BoxDecoration(
                                  color: AppColors.bad.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: AppColors.bad.withValues(alpha: 0.3),
                                  ),
                                ),
                                child: const Icon(
                                  LucideIcons.trash2,
                                  size: 18,
                                  color: AppColors.bad,
                                ),
                              ),
                              onDismissed: (_) =>
                                  _deleteSession(context, repo, session),
                              child: GlassCard(
                                padding: const EdgeInsets.all(14),
                                radius: 18,
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => RecipeSummaryScreen(
                                      session: session,
                                      showDoneButton: false,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: (allOk
                                                ? AppColors.good
                                                : AppColors.warn)
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        allOk
                                            ? LucideIcons.circleCheck
                                            : LucideIcons.triangleAlert,
                                        size: 18,
                                        color: allOk
                                            ? AppColors.good
                                            : AppColors.warn,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  session.recipeName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: AppType.body.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              if (session.demo)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    left: 6,
                                                  ),
                                                  child: Text(
                                                    s.weighDemoBadge,
                                                    style: AppType.label
                                                        .copyWith(
                                                      fontSize: 8.5,
                                                      color: AppColors.amberSoft,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '$dateStr · '
                                            '${formatRecipeGrams(session.totalWeight)} · '
                                            '${session.withinOrExactCount}/${session.ingredients.length}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppType.caption.copyWith(
                                              fontSize: 11,
                                              color: AppColors.textMuted,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      LucideIcons.chevronRight,
                                      size: 16,
                                      color: AppColors.textMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
