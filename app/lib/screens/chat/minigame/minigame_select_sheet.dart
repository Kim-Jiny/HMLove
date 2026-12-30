import 'package:flutter/material.dart';
import '../../../core/theme.dart';
import '../../../core/design_tokens.dart';

enum MiniGameType { roulette, ladder }

class MinigameSelectSheet extends StatelessWidget {
  const MinigameSelectSheet({super.key});

  static Future<MiniGameType?> show(BuildContext context) {
    return showModalBottomSheet<MiniGameType>(
      context: context,
      builder: (_) => const MinigameSelectSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: AppSpace.md),
            decoration: BoxDecoration(
              color: AppTheme.ink.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpace.sm),
            child: Text(
              '미니게임',
              style: TextStyle(
                fontSize: AppType.body,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTheme.lavenderSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.casino, color: AppTheme.lavender),
            ),
            title: const Text('룰렛돌리기'),
            subtitle: const Text(
              '옵션을 넣고 랜덤으로 결정!',
              style: TextStyle(fontSize: AppType.caption),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(context, MiniGameType.roulette),
          ),
          ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTheme.skySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.shuffle, color: AppTheme.sky),
            ),
            title: const Text('사다리타기'),
            subtitle: const Text(
              '참가자와 목표를 매칭!',
              style: TextStyle(fontSize: AppType.caption),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(context, MiniGameType.ladder),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
      ),
    );
  }
}
