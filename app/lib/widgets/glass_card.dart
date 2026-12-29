import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 22,
    this.onTap,
    this.borderColor,
    this.gradient,
    this.clip = false,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Gradient? gradient;
  final bool clip;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: gradient ?? AppGradients.surface,
      border: Border.all(color: borderColor ?? AppColors.stroke),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.28),
          blurRadius: 24,
          offset: const Offset(0, 14),
        ),
      ],
    );

    final content = Padding(padding: padding, child: child);

    Widget body = DecoratedBox(
      decoration: decoration,
      child: clip
          ? ClipRRect(borderRadius: BorderRadius.circular(radius), child: content)
          : content,
    );

    if (onTap != null) {
      body = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: body,
        ),
      );
    }

    return margin == null ? body : Padding(padding: margin!, child: body);
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing, this.color});

  final String text;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.label.copyWith(color: color ?? AppColors.textMuted),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}

class ThinDivider extends StatelessWidget {
  const ThinDivider({super.key, this.vertical = false, this.inset = 0});

  final bool vertical;
  final double inset;

  @override
  Widget build(BuildContext context) {
    if (vertical) {
      return Container(
        width: 1,
        height: double.infinity,
        margin: EdgeInsets.symmetric(vertical: inset),
        color: AppColors.stroke,
      );
    }
    return Container(
      height: 1,
      margin: EdgeInsets.symmetric(horizontal: inset),
      color: AppColors.stroke,
    );
  }
}
