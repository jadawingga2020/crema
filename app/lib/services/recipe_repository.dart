import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/recipe_models.dart';

/// Backward-compatible persistence layer for Recipe Scale Mode.
///
/// Uses versioned [SharedPreferences] keys separate from shot history
/// (`crema.shots.v1`), so espresso history and settings are never touched or
/// reset during upgrades.
///
/// IMPORTANT: Intentionally starts with an empty recipe list — CREMA does not
/// ship forced preset recipes or forced default tolerances.
class RecipeRepository extends ChangeNotifier {
  RecipeRepository(this._prefs);

  static const String schemaVersionKey = 'crema.recipes.schemaVersion';
  static const String recipesKey = 'crema.recipes.v1';
  static const String sessionsKey = 'crema.recipeSessions.v1';
  static const int currentSchemaVersion = 1;

  final SharedPreferences _prefs;
  List<DrinkRecipe> _recipes = [];
  List<RecipeSession> _sessions = [];
  bool _loaded = false;
  String? _lastLoadWarning;

  bool get loaded => _loaded;
  String? get lastLoadWarning => _lastLoadWarning;
  List<DrinkRecipe> get recipes => List.unmodifiable(_recipes);
  List<RecipeSession> get sessions => List.unmodifiable(_sessions);

  DrinkRecipe? recipeById(String id) {
    for (final recipe in _recipes) {
      if (recipe.id == id) return recipe;
    }
    return null;
  }

  RecipeSession? sessionById(String id) {
    for (final session in _sessions) {
      if (session.id == id) return session;
    }
    return null;
  }

  /// Loads recipe templates and historical sessions using non-destructive,
  /// backward-compatible migration. Never wipes existing espresso data.
  Future<void> load() async {
    _lastLoadWarning = null;
    final storedSchema = _prefs.getInt(schemaVersionKey) ?? 0;
    if (storedSchema < currentSchemaVersion) {
      // Future migrations belong here as `if (storedSchema < 2) { ... }`.
      await _prefs.setInt(schemaVersionKey, currentSchemaVersion);
    }

    _recipes = _decodeList<DrinkRecipe>(
      _prefs.getString(recipesKey),
      (map) => DrinkRecipe.fromJson(map),
      label: 'recipes',
    )..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    _sessions = _decodeList<RecipeSession>(
      _prefs.getString(sessionsKey),
      (map) => RecipeSession.fromJson(map),
      label: 'recipe sessions',
    )..sort((a, b) => b.completedAt.compareTo(a.completedAt));

    _loaded = true;
    notifyListeners();
  }

  List<T> _decodeList<T>(
    String? raw,
    T Function(Map<String, dynamic>) parser, {
    required String label,
  }) {
    if (raw == null || raw.isEmpty) return <T>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        _lastLoadWarning = 'Unexpected $label storage format.';
        return <T>[];
      }
      final items = <T>[];
      for (final entry in decoded) {
        if (entry is Map) {
          try {
            items.add(parser(Map<String, dynamic>.from(entry)));
          } catch (_) {
            _lastLoadWarning = 'Skipped a corrupted entry in $label.';
          }
        }
      }
      return items;
    } catch (_) {
      _lastLoadWarning = 'Could not read stored $label.';
      return <T>[];
    }
  }

  Future<DrinkRecipe> createRecipe({
    required String name,
    required List<RecipeIngredient> ingredients,
    double? coffeeDoseGrams,
    double? espressoYieldGrams,
    DateTime? now,
  }) async {
    final timestamp = now ?? DateTime.now();
    final ordered = _normalizeOrder(ingredients);
    final recipe = DrinkRecipe(
      id: generateRecipeId('recipe'),
      name: name.trim(),
      ingredients: ordered,
      createdAt: timestamp,
      updatedAt: timestamp,
      coffeeDoseGrams: coffeeDoseGrams,
      espressoYieldGrams: espressoYieldGrams,
    );
    _recipes = [recipe, ..._recipes];
    await _persistRecipes();
    notifyListeners();
    return recipe;
  }

  /// Updates an existing recipe template.
  ///
  /// Historical [RecipeSession] records remain untouched because every session
  /// stores its own immutable snapshot of names, targets, and tolerances.
  Future<void> updateRecipe(DrinkRecipe recipe, {DateTime? now}) async {
    final updated = recipe.copyWith(
      name: recipe.name.trim(),
      ingredients: _normalizeOrder(recipe.ingredients),
      updatedAt: now ?? DateTime.now(),
    );
    final index = _recipes.indexWhere((r) => r.id == updated.id);
    if (index == -1) {
      _recipes = [updated, ..._recipes];
    } else {
      final copy = [..._recipes];
      copy[index] = updated;
      copy.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      _recipes = copy;
    }
    await _persistRecipes();
    notifyListeners();
  }

  /// Duplicates an existing recipe template with new unique IDs.
  Future<DrinkRecipe> duplicateRecipe(
    String recipeId, {
    String? suffix,
    DateTime? now,
  }) async {
    final original = recipeById(recipeId);
    if (original == null) {
      throw StateError('Recipe not found: $recipeId');
    }
    final timestamp = now ?? DateTime.now();
    final copySuffix = (suffix == null || suffix.trim().isEmpty)
        ? ' (Copy)'
        : ' (${suffix.trim()})';
    final clonedIngredients = original.orderedIngredients
        .asMap()
        .entries
        .map(
          (entry) => entry.value.copyWith(
            id: generateRecipeId('ing'),
            order: entry.key,
          ),
        )
        .toList();
    final copy = DrinkRecipe(
      id: generateRecipeId('recipe'),
      name: '${original.name}$copySuffix',
      ingredients: clonedIngredients,
      createdAt: timestamp,
      updatedAt: timestamp,
      coffeeDoseGrams: original.coffeeDoseGrams,
      espressoYieldGrams: original.espressoYieldGrams,
    );
    _recipes = [copy, ..._recipes];
    await _persistRecipes();
    notifyListeners();
    return copy;
  }

  /// Deletes a recipe template. Existing [RecipeSession] history is preserved.
  Future<void> deleteRecipe(String recipeId) async {
    _recipes = _recipes.where((r) => r.id != recipeId).toList();
    await _persistRecipes();
    notifyListeners();
  }

  /// Saves an immutable [RecipeSession] snapshot to history.
  Future<void> saveSession(RecipeSession session) async {
    final withoutSame = _sessions.where((s) => s.id != session.id).toList();
    _sessions = [session, ...withoutSame]
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    await _persistSessions();
    notifyListeners();
  }

  Future<void> deleteSession(String sessionId) async {
    _sessions = _sessions.where((s) => s.id != sessionId).toList();
    await _persistSessions();
    notifyListeners();
  }

  Future<void> restoreSession(RecipeSession session) async {
    if (_sessions.any((s) => s.id == session.id)) return;
    _sessions = [..._sessions, session]
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    await _persistSessions();
    notifyListeners();
  }

  List<RecipeIngredient> _normalizeOrder(List<RecipeIngredient> items) {
    return items
        .asMap()
        .entries
        .map(
          (entry) => entry.value.copyWith(
            id: entry.value.id.isEmpty
                ? generateRecipeId('ing')
                : entry.value.id,
            name: entry.value.name.trim(),
            order: entry.key,
          ),
        )
        .toList();
  }

  Future<void> _persistRecipes() async {
    await _prefs.setInt(schemaVersionKey, currentSchemaVersion);
    await _prefs.setString(
      recipesKey,
      jsonEncode(_recipes.map((r) => r.toJson()).toList()),
    );
  }

  Future<void> _persistSessions() async {
    await _prefs.setInt(schemaVersionKey, currentSchemaVersion);
    await _prefs.setString(
      sessionsKey,
      jsonEncode(_sessions.map((s) => s.toJson()).toList()),
    );
  }
}
