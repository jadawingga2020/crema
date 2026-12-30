import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/localization.dart';
import '../../models/recipe_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';

/// Shared color mapping for Recipe Scale Mode tolerance states.
Color toleranceStatusColor(ToleranceStatus status) {
  switch (status) {
    case ToleranceStatus.exactTarget:
      return AppColors.good;
    case ToleranceStatus.withinRange:
      return AppColors.good;
    case ToleranceStatus.belowRange:
      return AppColors.warn;
    case ToleranceStatus.aboveRange:
      return AppColors.bad;
  }
}

/// Formats signed weight difference (e.g. `+2.0 g`, `−1.5 g`, `0.0 g`).
String formatSignedGrams(double value, {int decimals = 1}) {
  if (value.abs() < 1e-6) return '0.0 g';
  final sign = value > 0 ? '+' : '−';
  return '$sign${value.abs().toStringAsFixed(decimals)} g';
}

/// Formats a gram reading cleanly, preserving meaningful decimals up to 1–2
/// places so scale precision is visible without noisy trailing zeroes.
String formatRecipeGrams(double value) {
  final rounded1 = (value * 10).round() / 10;
  if ((value - rounded1).abs() < 0.01) {
    return '${value.toStringAsFixed(1)} g';
  }
  return '${value.toStringAsFixed(2)} g';
}

/// Pill badge displaying [ToleranceStatus].
class ToleranceStatusBadge extends StatelessWidget {
  const ToleranceStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final ToleranceStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final color = toleranceStatusColor(status);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 11,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: 0.34)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 5 : 6,
            height: compact ? 5 : 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              s.toleranceStatusLabel(status),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.label.copyWith(
                fontSize: compact ? 9.5 : 10.5,
                letterSpacing: 0.7,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal range bar showing Min Allowed, Target tick, Max Allowed, and the
/// live weight marker positioned smoothly across the user's tolerance band.
class ToleranceRangeBar extends StatelessWidget {
  const ToleranceRangeBar({
    super.key,
    required this.targetWeight,
    required this.minimumAllowed,
    required this.maximumAllowed,
    required this.actualWeight,
    required this.status,
  });

  final double targetWeight;
  final double minimumAllowed;
  final double maximumAllowed;
  final double actualWeight;
  final ToleranceStatus status;

  @override
  Widget build(BuildContext context) {
    final span = (maximumAllowed - minimumAllowed).abs();
    final padding = (span < 0.5 ? (targetWeight * 0.2).clamp(2.0, 20.0) : span * 0.65);
    final domainMin = (minimumAllowed - padding).clamp(0.0, double.infinity);
    final domainMax = maximumAllowed + padding;
    final domainSpan = (domainMax - domainMin).clamp(1.0, double.infinity);

    double pos(double value) =>
        ((value - domainMin) / domainSpan).clamp(0.0, 1.0);

    final minPos = pos(minimumAllowed);
    final maxPos = pos(maximumAllowed);
    final targetPos = pos(targetWeight);
    final actualPos = pos(actualWeight);
    final markerColor = toleranceStatusColor(status);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 28,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final bandLeft = minPos * width;
              final bandWidth = ((maxPos - minPos) * width).clamp(4.0, width);
              final targetX = (targetPos * width).clamp(2.0, width - 2.0);
              final markerX = (actualPos * width).clamp(7.0, width - 7.0);

              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.centerLeft,
                children: [
                  // Base track
                  Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.white06,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.strokeSoft),
                    ),
                  ),
                  // Acceptable tolerance band
                  Positioned(
                    left: bandLeft,
                    width: bandWidth,
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.good.withValues(alpha: 0.26),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.good.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                  ),
                  // Exact target tick
                  Positioned(
                    left: targetX - 1,
                    child: Container(
                      width: 2,
                      height: 16,
                      decoration: BoxDecoration(
                        color: AppColors.cream.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  // Live weight marker
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOutCubic,
                    left: markerX - 7,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: markerColor,
                        border: Border.all(color: AppColors.bg, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: markerColor.withValues(alpha: 0.55),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${context.strings.weighMinLabel} ${formatRecipeGrams(minimumAllowed)}',
                  maxLines: 1,
                  style: AppType.caption.copyWith(
                    fontSize: 9.5,
                    color: AppColors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Text(
                  '${context.strings.weighTargetLabel} ${formatRecipeGrams(targetWeight)}',
                  maxLines: 1,
                  style: AppType.caption.copyWith(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.cream.withValues(alpha: 0.85),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '${context.strings.weighMaxLabel} ${formatRecipeGrams(maximumAllowed)}',
                  maxLines: 1,
                  style: AppType.caption.copyWith(
                    fontSize: 9.5,
                    color: AppColors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Compact banner showing a recipe's coffee bean dose, extraction yield,
/// and auto-calculated brew ratio (e.g. `Dose 18.0 g → Yield 36.0 g · 1:2.0`).
class CoffeeSpecBanner extends StatelessWidget {
  const CoffeeSpecBanner({
    super.key,
    this.coffeeDoseGrams,
    this.espressoYieldGrams,
    this.compact = false,
  });

  final double? coffeeDoseGrams;
  final double? espressoYieldGrams;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final dose = coffeeDoseGrams;
    final yieldG = espressoYieldGrams;
    if (dose == null && yieldG == null) return const SizedBox.shrink();

    final ratio = (dose != null && yieldG != null && dose > 0 && yieldG > 0)
        ? yieldG / dose
        : null;

    final parts = <String>[];
    if (dose != null && yieldG != null) {
      parts.add(
        '${s.coffeeSpecDoseShort} ${formatRecipeGrams(dose)} → '
        '${s.coffeeSpecYieldShort} ${formatRecipeGrams(yieldG)}',
      );
    } else if (dose != null) {
      parts.add('${s.coffeeSpecDoseShort} ${formatRecipeGrams(dose)}');
    } else if (yieldG != null) {
      parts.add('${s.coffeeSpecYieldShort} ${formatRecipeGrams(yieldG)}');
    }
    if (ratio != null) {
      parts.add(formatBrewRatio(ratio));
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 6 : 8,
      ),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.amber.withValues(alpha: 0.24),
        ),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Icon(
            LucideIcons.coffee,
            size: compact ? 13 : 15,
            color: AppColors.amberSoft,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              parts.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.caption.copyWith(
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w600,
                color: AppColors.amberSoft,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular dark icon button matching CREMA's existing modal/screen headers.
class RecipeIconButton extends StatelessWidget {
  const RecipeIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.color,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final btn = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.white06,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.stroke),
          ),
          child: Icon(
            icon,
            size: 17,
            color: color ?? AppColors.cream,
          ),
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}
