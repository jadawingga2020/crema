import 'package:flutter/foundation.dart';

/// Weight status relative to a user-defined target and custom tolerance range.
enum ToleranceStatus {
  belowRange,
  withinRange,
  exactTarget,
  aboveRange,
}

/// Lifecycle outcome of a recorded [RecipeSession].
enum RecipeSessionStatus {
  completed,
  partial,
  cancelled,
}

/// A single ingredient entry inside an editable [DrinkRecipe] template.
///
/// IMPORTANT: There are NO implicit default tolerances. [targetWeight],
/// [allowedBelow], and [allowedAbove] remain `null` until explicitly set by
/// the user.
@immutable
class RecipeIngredient {
  const RecipeIngredient({
    required this.id,
    required this.name,
    required this.order,
    this.targetWeight,
    this.allowedBelow,
    this.allowedAbove,
  });

  final String id;
  final String name;
  final int order;
  final double? targetWeight;
  final double? allowedBelow;
  final double? allowedAbove;

  /// True when the user has supplied explicit target and both tolerance bounds.
  bool get hasToleranceConfigured =>
      allowedBelow != null && allowedAbove != null;

  /// Minimum acceptable weight (`Target − Allowed Below`), or `null` if incomplete.
  double? get minimumAllowed {
    final target = targetWeight;
    final below = allowedBelow;
    if (target == null || below == null) return null;
    return target - below;
  }

  /// Maximum acceptable weight (`Target + Allowed Above`), or `null` if incomplete.
  double? get maximumAllowed {
    final target = targetWeight;
    final above = allowedAbove;
    if (target == null || above == null) return null;
    return target + above;
  }

  /// Returns true only when name, target, allowedBelow, allowedAbove, and
  /// minimumAllowed satisfy all validation rules.
  bool get isValid {
    if (name.trim().isEmpty) return false;
    final target = targetWeight;
    final below = allowedBelow;
    final above = allowedAbove;
    if (target == null || !target.isFinite || target <= 0) return false;
    if (below == null || !below.isFinite || below < 0) return false;
    if (above == null || !above.isFinite || above < 0) return false;
    final min = target - below;
    if (!min.isFinite || min < -1e-6) return false;
    return true;
  }

  RecipeIngredient copyWith({
    String? id,
    String? name,
    int? order,
    Object? targetWeight = _unset,
    Object? allowedBelow = _unset,
    Object? allowedAbove = _unset,
  }) {
    return RecipeIngredient(
      id: id ?? this.id,
      name: name ?? this.name,
      order: order ?? this.order,
      targetWeight: identical(targetWeight, _unset)
          ? this.targetWeight
          : (targetWeight as num?)?.toDouble(),
      allowedBelow: identical(allowedBelow, _unset)
          ? this.allowedBelow
          : (allowedBelow as num?)?.toDouble(),
      allowedAbove: identical(allowedAbove, _unset)
          ? this.allowedAbove
          : (allowedAbove as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'order': order,
        if (targetWeight != null) 'targetWeight': targetWeight,
        if (allowedBelow != null) 'allowedBelow': allowedBelow,
        if (allowedAbove != null) 'allowedAbove': allowedAbove,
      };

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    return RecipeIngredient(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      order: (json['order'] as num?)?.toInt() ?? 0,
      targetWeight: (json['targetWeight'] as num?)?.toDouble(),
      allowedBelow: (json['allowedBelow'] as num?)?.toDouble(),
      allowedAbove: (json['allowedAbove'] as num?)?.toDouble(),
    );
  }
}

/// Editable recipe template created by the user.
///
/// Modifying a [DrinkRecipe] never alters any previously saved [RecipeSession].
@immutable
class DrinkRecipe {
  const DrinkRecipe({
    required this.id,
    required this.name,
    required this.ingredients,
    required this.createdAt,
    required this.updatedAt,
    this.coffeeDoseGrams,
    this.espressoYieldGrams,
  });

  final String id;
  final String name;
  final List<RecipeIngredient> ingredients;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Optional coffee bean dose used for this drink (grams).
  final double? coffeeDoseGrams;

  /// Optional target espresso extraction yield for this drink (grams).
  final double? espressoYieldGrams;

  /// True when either [coffeeDoseGrams] or [espressoYieldGrams] is recorded.
  bool get hasCoffeeSpec =>
      coffeeDoseGrams != null || espressoYieldGrams != null;

  /// Computed brew ratio (`yield / dose`) when both values are positive.
  double? get brewRatio {
    final dose = coffeeDoseGrams;
    final yieldG = espressoYieldGrams;
    if (dose == null || yieldG == null || dose <= 0 || yieldG <= 0) {
      return null;
    }
    return yieldG / dose;
  }

  /// Ingredients sorted by their explicit [RecipeIngredient.order].
  List<RecipeIngredient> get orderedIngredients {
    final copy = [...ingredients];
    copy.sort((a, b) => a.order.compareTo(b.order));
    return copy;
  }

  /// Sum of configured ingredient target weights (ignores unconfigured rows).
  double get totalTargetWeight => ingredients.fold<double>(
        0.0,
        (sum, item) => sum + (item.targetWeight ?? 0.0),
      );

  /// True when the recipe can start a live weighing session.
  bool get isReadyToWeigh =>
      name.trim().isNotEmpty &&
      ingredients.isNotEmpty &&
      ingredients.every((item) => item.isValid);

  DrinkRecipe copyWith({
    String? id,
    String? name,
    List<RecipeIngredient>? ingredients,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? coffeeDoseGrams = _unset,
    Object? espressoYieldGrams = _unset,
  }) {
    return DrinkRecipe(
      id: id ?? this.id,
      name: name ?? this.name,
      ingredients: ingredients ?? this.ingredients,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      coffeeDoseGrams: identical(coffeeDoseGrams, _unset)
          ? this.coffeeDoseGrams
          : (coffeeDoseGrams as num?)?.toDouble(),
      espressoYieldGrams: identical(espressoYieldGrams, _unset)
          ? this.espressoYieldGrams
          : (espressoYieldGrams as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'ingredients': orderedIngredients.map((i) => i.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        if (coffeeDoseGrams != null) 'coffeeDoseGrams': coffeeDoseGrams,
        if (espressoYieldGrams != null)
          'espressoYieldGrams': espressoYieldGrams,
      };

  factory DrinkRecipe.fromJson(Map<String, dynamic> json) {
    final rawIngredients = (json['ingredients'] as List?) ?? const [];
    final parsed = <RecipeIngredient>[];
    for (var i = 0; i < rawIngredients.length; i++) {
      final entry = rawIngredients[i];
      if (entry is Map) {
        parsed.add(
          RecipeIngredient.fromJson(Map<String, dynamic>.from(entry)),
        );
      }
    }
    parsed.sort((a, b) => a.order.compareTo(b.order));
    final created = DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    final updated = DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
        created;
    return DrinkRecipe(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      ingredients: parsed,
      createdAt: created,
      updatedAt: updated,
      coffeeDoseGrams: (json['coffeeDoseGrams'] as num?)?.toDouble(),
      espressoYieldGrams: (json['espressoYieldGrams'] as num?)?.toDouble(),
    );
  }
}

/// Immutable snapshot of one weighed ingredient inside a [RecipeSession].
///
/// Preserves the ingredient name, target weight, and tolerance bounds used at
/// the time of weighing so later template edits cannot corrupt history.
@immutable
class RecipeSessionIngredient {
  const RecipeSessionIngredient({
    required this.id,
    required this.name,
    required this.order,
    required this.targetWeight,
    required this.allowedBelow,
    required this.allowedAbove,
    required this.minimumAllowed,
    required this.maximumAllowed,
    required this.actualWeight,
    required this.cumulativeWeight,
    required this.previousReferenceWeight,
    required this.difference,
    required this.status,
    required this.recordedAt,
    this.templateIngredientId,
    this.wasEdited = false,
    this.revisionCount = 0,
    this.originalActualWeight,
    this.editedAt,
  });

  final String id;
  final String? templateIngredientId;
  final String name;
  final int order;
  final double targetWeight;
  final double allowedBelow;
  final double allowedAbove;
  final double minimumAllowed;
  final double maximumAllowed;
  final double actualWeight;
  final double cumulativeWeight;
  final double previousReferenceWeight;
  final double difference;
  final ToleranceStatus status;
  final DateTime recordedAt;
  final bool wasEdited;
  final int revisionCount;
  final double? originalActualWeight;
  final DateTime? editedAt;

  RecipeSessionIngredient copyWith({
    double? actualWeight,
    double? cumulativeWeight,
    double? previousReferenceWeight,
    double? difference,
    ToleranceStatus? status,
    DateTime? recordedAt,
    bool? wasEdited,
    int? revisionCount,
    double? originalActualWeight,
    DateTime? editedAt,
  }) {
    return RecipeSessionIngredient(
      id: id,
      templateIngredientId: templateIngredientId,
      name: name,
      order: order,
      targetWeight: targetWeight,
      allowedBelow: allowedBelow,
      allowedAbove: allowedAbove,
      minimumAllowed: minimumAllowed,
      maximumAllowed: maximumAllowed,
      actualWeight: actualWeight ?? this.actualWeight,
      cumulativeWeight: cumulativeWeight ?? this.cumulativeWeight,
      previousReferenceWeight:
          previousReferenceWeight ?? this.previousReferenceWeight,
      difference: difference ?? this.difference,
      status: status ?? this.status,
      recordedAt: recordedAt ?? this.recordedAt,
      wasEdited: wasEdited ?? this.wasEdited,
      revisionCount: revisionCount ?? this.revisionCount,
      originalActualWeight: originalActualWeight ?? this.originalActualWeight,
      editedAt: editedAt ?? this.editedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (templateIngredientId != null)
          'templateIngredientId': templateIngredientId,
        'name': name,
        'order': order,
        'targetWeight': targetWeight,
        'allowedBelow': allowedBelow,
        'allowedAbove': allowedAbove,
        'minimumAllowed': minimumAllowed,
        'maximumAllowed': maximumAllowed,
        'actualWeight': actualWeight,
        'cumulativeWeight': cumulativeWeight,
        'previousReferenceWeight': previousReferenceWeight,
        'difference': difference,
        'status': status.name,
        'recordedAt': recordedAt.toIso8601String(),
        'wasEdited': wasEdited,
        'revisionCount': revisionCount,
        if (originalActualWeight != null)
          'originalActualWeight': originalActualWeight,
        if (editedAt != null) 'editedAt': editedAt!.toIso8601String(),
      };

  factory RecipeSessionIngredient.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String?;
    final status = ToleranceStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => ToleranceStatus.withinRange,
    );
    return RecipeSessionIngredient(
      id: (json['id'] as String?) ?? '',
      templateIngredientId: json['templateIngredientId'] as String?,
      name: (json['name'] as String?) ?? '',
      order: (json['order'] as num?)?.toInt() ?? 0,
      targetWeight: (json['targetWeight'] as num?)?.toDouble() ?? 0.0,
      allowedBelow: (json['allowedBelow'] as num?)?.toDouble() ?? 0.0,
      allowedAbove: (json['allowedAbove'] as num?)?.toDouble() ?? 0.0,
      minimumAllowed: (json['minimumAllowed'] as num?)?.toDouble() ?? 0.0,
      maximumAllowed: (json['maximumAllowed'] as num?)?.toDouble() ?? 0.0,
      actualWeight: (json['actualWeight'] as num?)?.toDouble() ?? 0.0,
      cumulativeWeight: (json['cumulativeWeight'] as num?)?.toDouble() ?? 0.0,
      previousReferenceWeight:
          (json['previousReferenceWeight'] as num?)?.toDouble() ?? 0.0,
      difference: (json['difference'] as num?)?.toDouble() ?? 0.0,
      status: status,
      recordedAt: DateTime.tryParse((json['recordedAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      wasEdited: (json['wasEdited'] as bool?) ?? false,
      revisionCount: (json['revisionCount'] as num?)?.toInt() ?? 0,
      originalActualWeight: (json['originalActualWeight'] as num?)?.toDouble(),
      editedAt: json['editedAt'] == null
          ? null
          : DateTime.tryParse(json['editedAt'] as String),
    );
  }
}

/// Immutable historical record of a Recipe Scale Mode weighing session.
@immutable
class RecipeSession {
  const RecipeSession({
    required this.id,
    required this.recipeId,
    required this.recipeName,
    required this.startedAt,
    required this.completedAt,
    required this.initialBaselineWeight,
    required this.totalWeight,
    required this.status,
    required this.ingredients,
    this.demo = false,
    this.scaleName,
    this.scaleId,
    this.coffeeDoseGrams,
    this.espressoYieldGrams,
  });

  final String id;
  final String recipeId;
  final String recipeName;
  final DateTime startedAt;
  final DateTime completedAt;
  final double initialBaselineWeight;
  final double totalWeight;
  final RecipeSessionStatus status;
  final List<RecipeSessionIngredient> ingredients;
  final bool demo;
  final String? scaleName;
  final String? scaleId;
  final double? coffeeDoseGrams;
  final double? espressoYieldGrams;

  bool get hasCoffeeSpec =>
      coffeeDoseGrams != null || espressoYieldGrams != null;

  double? get brewRatio {
    final dose = coffeeDoseGrams;
    final yieldG = espressoYieldGrams;
    if (dose == null || yieldG == null || dose <= 0 || yieldG <= 0) {
      return null;
    }
    return yieldG / dose;
  }

  int get withinOrExactCount => ingredients
      .where(
        (i) =>
            i.status == ToleranceStatus.withinRange ||
            i.status == ToleranceStatus.exactTarget,
      )
      .length;

  int get outOfRangeCount => ingredients
      .where(
        (i) =>
            i.status == ToleranceStatus.belowRange ||
            i.status == ToleranceStatus.aboveRange,
      )
      .length;

  bool get hasRevisions => ingredients.any((i) => i.wasEdited);

  Map<String, dynamic> toJson() => {
        'id': id,
        'recipeId': recipeId,
        'recipeName': recipeName,
        'startedAt': startedAt.toIso8601String(),
        'completedAt': completedAt.toIso8601String(),
        'initialBaselineWeight': initialBaselineWeight,
        'totalWeight': totalWeight,
        'status': status.name,
        'ingredients': ingredients.map((i) => i.toJson()).toList(),
        'demo': demo,
        if (scaleName != null) 'scaleName': scaleName,
        if (scaleId != null) 'scaleId': scaleId,
        if (coffeeDoseGrams != null) 'coffeeDoseGrams': coffeeDoseGrams,
        if (espressoYieldGrams != null)
          'espressoYieldGrams': espressoYieldGrams,
      };

  factory RecipeSession.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String?;
    final status = RecipeSessionStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => RecipeSessionStatus.completed,
    );
    final rawIngredients = (json['ingredients'] as List?) ?? const [];
    final parsed = <RecipeSessionIngredient>[];
    for (final entry in rawIngredients) {
      if (entry is Map) {
        parsed.add(
          RecipeSessionIngredient.fromJson(Map<String, dynamic>.from(entry)),
        );
      }
    }
    parsed.sort((a, b) => a.order.compareTo(b.order));
    final started = DateTime.tryParse((json['startedAt'] as String?) ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    final completed =
        DateTime.tryParse((json['completedAt'] as String?) ?? '') ?? started;
    return RecipeSession(
      id: (json['id'] as String?) ?? '',
      recipeId: (json['recipeId'] as String?) ?? '',
      recipeName: (json['recipeName'] as String?) ?? '',
      startedAt: started,
      completedAt: completed,
      initialBaselineWeight:
          (json['initialBaselineWeight'] as num?)?.toDouble() ?? 0.0,
      totalWeight: (json['totalWeight'] as num?)?.toDouble() ?? 0.0,
      status: status,
      ingredients: parsed,
      demo: (json['demo'] as bool?) ?? false,
      scaleName: json['scaleName'] as String?,
      scaleId: json['scaleId'] as String?,
      coffeeDoseGrams: (json['coffeeDoseGrams'] as num?)?.toDouble(),
      espressoYieldGrams: (json['espressoYieldGrams'] as num?)?.toDouble(),
    );
  }
}

const Object _unset = Object();

int _recipeIdCounter = 0;

/// Generates a unique, monotonic ID without requiring an extra package.
String generateRecipeId(String prefix) {
  _recipeIdCounter++;
  final micros = DateTime.now().microsecondsSinceEpoch;
  return '$prefix-$micros-$_recipeIdCounter';
}
