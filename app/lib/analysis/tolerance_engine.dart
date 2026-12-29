import 'package:flutter/foundation.dart';

import '../models/recipe_models.dart';

/// Structured validation errors for user-defined recipe ingredients.
enum ToleranceValidationError {
  emptyName,
  missingTarget,
  invalidTarget,
  missingBelow,
  negativeBelow,
  missingAbove,
  negativeAbove,
  negativeMinimum,
}

/// Evaluation result of an actual ingredient weight against its user-defined
/// target and custom asymmetric tolerance bounds.
@immutable
class ToleranceEvaluation {
  const ToleranceEvaluation({
    required this.targetWeight,
    required this.allowedBelow,
    required this.allowedAbove,
    required this.minimumAllowed,
    required this.maximumAllowed,
    required this.actualWeight,
    required this.difference,
    required this.status,
  });

  final double targetWeight;
  final double allowedBelow;
  final double allowedAbove;
  final double minimumAllowed;
  final double maximumAllowed;
  final double actualWeight;
  final double difference;
  final ToleranceStatus status;

  bool get isOutOfRange =>
      status == ToleranceStatus.belowRange ||
      status == ToleranceStatus.aboveRange;

  bool get isAcceptable =>
      status == ToleranceStatus.withinRange ||
      status == ToleranceStatus.exactTarget;
}

/// Pure tolerance calculation and validation engine for Recipe Scale Mode.
///
/// Formulas:
/// - `minimumAllowed = targetWeight - allowedBelow`
/// - `maximumAllowed = targetWeight + allowedAbove`
/// - `difference = actualWeight - targetWeight`
///
/// Boundary values `minimumAllowed` and `maximumAllowed` are inclusive and
/// evaluate to [ToleranceStatus.withinRange] (or [ToleranceStatus.exactTarget]
/// when the corresponding tolerance is `0` and actual equals target).
class ToleranceEngine {
  const ToleranceEngine._();

  /// Tiny epsilon strictly for IEEE-754 floating-point subtraction artifacts
  /// (e.g. `150.0 - 0.3` vs `149.7`). Never widens user-chosen tolerances.
  static const double epsilon = 1e-6;

  static double minimumAllowed({
    required double targetWeight,
    required double allowedBelow,
  }) =>
      _cleanZero(targetWeight - allowedBelow);

  static double maximumAllowed({
    required double targetWeight,
    required double allowedAbove,
  }) =>
      _cleanZero(targetWeight + allowedAbove);

  /// Evaluates [actualWeight] against the explicit bounds.
  ///
  /// Throws [ArgumentError] if target or tolerances violate invariants.
  static ToleranceEvaluation evaluate({
    required double targetWeight,
    required double allowedBelow,
    required double allowedAbove,
    required double actualWeight,
  }) {
    final errors = validateValues(
      targetWeight: targetWeight,
      allowedBelow: allowedBelow,
      allowedAbove: allowedAbove,
    );
    if (errors.isNotEmpty) {
      throw ArgumentError(
        'Invalid tolerance configuration: ${errors.map((e) => e.name).join(', ')}',
      );
    }
    if (!actualWeight.isFinite) {
      throw ArgumentError.value(actualWeight, 'actualWeight', 'Must be finite');
    }

    final min = minimumAllowed(
      targetWeight: targetWeight,
      allowedBelow: allowedBelow,
    );
    final max = maximumAllowed(
      targetWeight: targetWeight,
      allowedAbove: allowedAbove,
    );
    final diff = _cleanZero(actualWeight - targetWeight);

    final ToleranceStatus status;
    if (actualWeight < min - epsilon) {
      status = ToleranceStatus.belowRange;
    } else if (actualWeight > max + epsilon) {
      status = ToleranceStatus.aboveRange;
    } else if ((actualWeight - targetWeight).abs() <= epsilon) {
      status = ToleranceStatus.exactTarget;
    } else {
      status = ToleranceStatus.withinRange;
    }

    return ToleranceEvaluation(
      targetWeight: targetWeight,
      allowedBelow: allowedBelow,
      allowedAbove: allowedAbove,
      minimumAllowed: min,
      maximumAllowed: max,
      actualWeight: actualWeight,
      difference: diff,
      status: status,
    );
  }

  /// Validates numeric target and tolerance values without modifying them.
  static List<ToleranceValidationError> validateValues({
    required double? targetWeight,
    required double? allowedBelow,
    required double? allowedAbove,
  }) {
    final errors = <ToleranceValidationError>[];
    if (targetWeight == null) {
      errors.add(ToleranceValidationError.missingTarget);
    } else if (!targetWeight.isFinite || targetWeight <= 0) {
      errors.add(ToleranceValidationError.invalidTarget);
    }

    if (allowedBelow == null) {
      errors.add(ToleranceValidationError.missingBelow);
    } else if (!allowedBelow.isFinite || allowedBelow < 0) {
      errors.add(ToleranceValidationError.negativeBelow);
    }

    if (allowedAbove == null) {
      errors.add(ToleranceValidationError.missingAbove);
    } else if (!allowedAbove.isFinite || allowedAbove < 0) {
      errors.add(ToleranceValidationError.negativeAbove);
    }

    if (targetWeight != null &&
        targetWeight.isFinite &&
        targetWeight > 0 &&
        allowedBelow != null &&
        allowedBelow.isFinite &&
        allowedBelow >= 0) {
      if (targetWeight - allowedBelow < -epsilon) {
        errors.add(ToleranceValidationError.negativeMinimum);
      }
    }

    return errors;
  }

  /// Validates an entire [RecipeIngredient], including its name.
  static List<ToleranceValidationError> validateIngredient(
    RecipeIngredient ingredient,
  ) {
    final errors = <ToleranceValidationError>[];
    if (ingredient.name.trim().isEmpty) {
      errors.add(ToleranceValidationError.emptyName);
    }
    errors.addAll(
      validateValues(
        targetWeight: ingredient.targetWeight,
        allowedBelow: ingredient.allowedBelow,
        allowedAbove: ingredient.allowedAbove,
      ),
    );
    return errors;
  }

  /// Evaluates an actual weight for a validated [RecipeIngredient].
  static ToleranceEvaluation evaluateIngredient(
    RecipeIngredient ingredient,
    double actualWeight,
  ) {
    final errors = validateIngredient(ingredient);
    if (errors.isNotEmpty) {
      throw ArgumentError(
        'Ingredient "${ingredient.name}" is not configured: '
        '${errors.map((e) => e.name).join(', ')}',
      );
    }
    return evaluate(
      targetWeight: ingredient.targetWeight!,
      allowedBelow: ingredient.allowedBelow!,
      allowedAbove: ingredient.allowedAbove!,
      actualWeight: actualWeight,
    );
  }

  /// Returns a map of ingredient ID -> validation errors for invalid rows.
  static Map<String, List<ToleranceValidationError>> validateRecipe(
    DrinkRecipe recipe,
  ) {
    final result = <String, List<ToleranceValidationError>>{};
    for (final ingredient in recipe.orderedIngredients) {
      final errors = validateIngredient(ingredient);
      if (errors.isNotEmpty) {
        result[ingredient.id] = errors;
      }
    }
    return result;
  }

  static double _cleanZero(double value) =>
      value.abs() < 1e-9 ? 0.0 : value;
}
