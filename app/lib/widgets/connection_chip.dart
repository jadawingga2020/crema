import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../l10n/app_strings.dart';
import '../l10n/localization.dart';
import '../services/ble/scale_controller.dart';
import '../theme/app_theme.dart';

class ConnectionChip extends StatelessWidget {
  const ConnectionChip({
    super.key,
    required this.status,
    this.name,
    this.onTap,
  });

  final ScaleStatus status;
  final String? name;
  final VoidCallback? onTap;

  Color get _color {
    switch (status) {
      case ScaleStatus.connected:
        return AppColors.good;
      case ScaleStatus.demo:
        return AppColors.amber;
      case ScaleStatus.connecting:
        return AppColors.warn;
      case ScaleStatus.disconnected:
        return AppColors.textMuted;
    }
  }

  String _label(AppStrings s) {
    switch (status) {
      case ScaleStatus.connected:
        return (name == null || name!.isEmpty) ? s.scaleFallback : name!;
      case ScaleStatus.demo:
        return s.demoLabel;
      case ScaleStatus.connecting:
        return s.connectingLabel;
      case ScaleStatus.disconnected:
        return s.connectLabel;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.fromLTRB(11, 8, 9, 8),
          decoration: BoxDecoration(
            color: AppColors.white06,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.stroke),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _color,
                  boxShadow: [
                    if (status != ScaleStatus.disconnected)
                      BoxShadow(color: _color.withValues(alpha: 0.5), blurRadius: 8),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 96),
                child: Text(
                  _label(s),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.caption.copyWith(
                    color: AppColors.cream,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(LucideIcons.chevronDown, size: 13, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
