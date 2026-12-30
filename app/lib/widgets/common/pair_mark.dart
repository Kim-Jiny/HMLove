import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// 앱의 표식: 겹친 두 원 (나의 색, 상대의 색).
class PairMark extends StatelessWidget {
  final double size;
  const PairMark({super.key, this.size = 72});

  @override
  Widget build(BuildContext context) {
    Widget circle(Color color) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    return ExcludeSemantics(
      child: SizedBox(
        width: size * 1.62,
        height: size,
        child: Stack(
          children: [
            circle(AppTheme.primaryColor),
            Positioned(
              left: size * 0.62,
              child: circle(AppTheme.youColor.withValues(alpha: 0.85)),
            ),
          ],
        ),
      ),
    );
  }
}
