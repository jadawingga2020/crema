import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../l10n/localization.dart';
import '../theme/app_theme.dart';

class CremaNavBar extends StatelessWidget {
  const CremaNavBar({
    super.key,
    required this.index,
    required this.onChanged,
  });

  final int index;
  final ValueChanged<int> onChanged;

  static const _icons = [
    LucideIcons.coffee,
    LucideIcons.lineChart,
    LucideIcons.slidersHorizontal,
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final labels = [s.navBrew, s.navHistory, s.navSettings];
    final bottom = MediaQuery.paddingOf(context).bottom;
    // Keep a clear gap above Android's gesture bar / three-button navigation
    // so the tab pills never touch the system back button.
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, bottom > 0 ? bottom + 6 : 18),
      child: Container(
        height: 62,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x1AFFFFFF), Color(0x0AFFFFFF)],
          ),
          color: AppColors.surface.withValues(alpha: 0.86),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.stroke),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: List.generate(_icons.length, (i) {
            final selected = i == index;
            final icon = _icons[i];
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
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
                          ? AppColors.amber.withValues(alpha: 0.22)
                          : Colors.transparent,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          icon,
                          size: 19,
                          color: selected
                              ? AppColors.amberSoft
                              : AppColors.textMuted,
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          child: selected
                              ? Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: Text(
                                    labels[i],
                                    style: AppType.body.copyWith(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.cream,
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
