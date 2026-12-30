import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../l10n/localization.dart';
import '../theme/app_theme.dart';

class CremaNavBar extends StatelessWidget {
  const CremaNavBar({
    super.key,
    required this.index,
    required this.onChanged,
    this.locked = false,
  });

  final int index;
  final ValueChanged<int> onChanged;
  final bool locked;

  static const _icons = [
    LucideIcons.coffee,
    LucideIcons.scale,
    LucideIcons.history,
    LucideIcons.slidersHorizontal,
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final labels = [s.navBrew, s.navRecipeScale, s.navHistory, s.navSettings];
    final bottom = MediaQuery.paddingOf(context).bottom;
    // Keep a clear gap above Android's gesture bar / three-button navigation
    // so the tab pills never touch the system back button.
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, bottom > 0 ? bottom + 6 : 18),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            height: 64,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xF0201B16), Color(0xF514110E)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.strokeStrong),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.52),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              children: List.generate(_icons.length, (i) {
                final selected = i == index;
                final icon = _icons[i];
                final iconColor = selected
                    ? AppColors.amberSoft
                    : locked
                    ? AppColors.textMuted.withValues(alpha: 0.35)
                    : AppColors.textSecondary;
                final textColor = selected
                    ? AppColors.cream
                    : locked
                    ? AppColors.textMuted.withValues(alpha: 0.35)
                    : AppColors.textMuted;
                return Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => onChanged(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: selected
                              ? LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    AppColors.amber.withValues(alpha: 0.16),
                                    AppColors.amberDeep.withValues(alpha: 0.08),
                                  ],
                                )
                              : null,
                          border: Border.all(
                            color: selected
                                ? AppColors.amber.withValues(alpha: 0.24)
                                : Colors.transparent,
                          ),
                        ),
                        child: Semantics(
                          selected: selected,
                          button: true,
                          label: labels[i],
                          excludeSemantics: true,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(icon, size: 19, color: iconColor),
                              const SizedBox(height: 2),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    labels[i],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppType.caption.copyWith(
                                      fontSize: 10.5,
                                      height: 1.1,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
