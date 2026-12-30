import 'package:flutter/material.dart';

import '../l10n/localization.dart';
import '../models/shot.dart';
import '../theme/app_theme.dart';

class DiagnosisBadge extends StatelessWidget {
  const DiagnosisBadge({
    super.key,
    required this.diagnosis,
    this.compact = false,
  });

  final ShotDiagnosis diagnosis;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: compact ? 5 : 7,
      ),
      decoration: BoxDecoration(
        color: diagnosis.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: diagnosis.color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(diagnosis.icon, size: compact ? 12 : 14, color: diagnosis.color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              context.strings.diagnosisLabel(diagnosis),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.caption.copyWith(
                color: diagnosis.color,
                fontWeight: FontWeight.w600,
                fontSize: compact ? 10.5 : 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
