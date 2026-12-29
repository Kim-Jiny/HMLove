import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/poke.dart';
import '../cute/mood_face.dart';
import '../cute/motion.dart';
import '../../core/design_tokens.dart';

/// 길게 눌렀을 때 뜨는 콕 스티커 선택 시트. 고른 종류를 돌려준다.
Future<PokeKind?> showPokePickerSheet(BuildContext context) {
  return showModalBottomSheet<PokeKind>(
    context: context,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.xl,
          AppSpace.xs,
          AppSpace.xl,
          AppSpace.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '어떤 마음을 보낼까요?',
              style: TextStyle(
                fontSize: AppType.title,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              '고르면 바로 상대에게 콕이 가요',
              style: TextStyle(
                fontSize: AppType.sub,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpace.xl),
            Wrap(
              spacing: 14,
              runSpacing: 16,
              alignment: WrapAlignment.center,
              children: [
                for (final e in PokeKind.values.indexed)
                  FadeSlideIn(
                    index: e.$1 ~/ 3,
                    child: Bouncy(
                      pressedScale: 0.88,
                      onTap: () => Navigator.pop(context, e.$2),
                      child: SizedBox(
                        width: 92,
                        child: Column(
                          children: [
                            MoodFace(moodKey: e.$2.moodKey, size: 64),
                            const SizedBox(height: AppSpace.sm),
                            Text(
                              e.$2.label,
                              style: const TextStyle(
                                fontSize: AppType.sub,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
