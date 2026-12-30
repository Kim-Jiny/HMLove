import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/next_anniversary.dart';
import '../../../core/theme.dart';
import '../../../providers/couple_provider.dart';
import '../../../core/design_tokens.dart';

/// 일정 탭 맨 위의 다음 기념일. 누르면 기념일 목록.
class NextAnniversaryBanner extends ConsumerWidget {
  const NextAnniversaryBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = nextAnniversary(ref.watch(coupleProvider).couple?.startDate);
    if (next == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.xs,
      ),
      child: Material(
        color: AppTheme.usSoft,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/anniversary'),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.lg,
              vertical: AppSpace.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${next['name']} · ${DateFormat('M월 d일 (E)', 'ko').format(next['date'] as DateTime)}',
                    style: TextStyle(
                      fontSize: AppType.sub,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                Text(
                  'D-${next['daysLeft']}',
                  style: TextStyle(
                    fontSize: AppType.heading,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.usColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
