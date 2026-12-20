import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class CremaLogo extends StatelessWidget {
  const CremaLogo({super.key, this.fontSize = 26, this.showDot = true});

  final double fontSize;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: AppType.display.copyWith(
          fontSize: fontSize,
          letterSpacing: -1.4,
          fontWeight: FontWeight.w600,
        ),
        children: [
          const TextSpan(text: 'crema'),
          if (showDot)
            TextSpan(
              text: '.',
              style: TextStyle(color: AppColors.amber, fontSize: fontSize * 1.05),
            ),
        ],
      ),
    );
  }
}
