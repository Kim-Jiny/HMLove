import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../providers/fight_provider.dart';
import '../../widgets/soft_ui.dart';
import '../../widgets/cute/mood_face.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/state_views.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';

enum FightFilter { all, unresolved, resolved }

class FightListScreen extends ConsumerStatefulWidget {
  const FightListScreen({super.key});

  @override
  ConsumerState<FightListScreen> createState() => _FightListScreenState();
}

class _FightListScreenState extends ConsumerState<FightListScreen> {
  FightFilter _currentFilter = FightFilter.all;
  final Set<String> _expandedIds = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(fightProvider.notifier).fetchFights();
    });
  }

  @override
  Widget build(BuildContext context) {
    final fightState = ref.watch(fightProvider);
    final allFights = fightState.fights;

    // Filter fights
    final fights = allFights.where((fight) {
      switch (_currentFilter) {
        case FightFilter.all:
          return true;
        case FightFilter.unresolved:
          return !fight.isResolved;
        case FightFilter.resolved:
          return fight.isResolved;
      }
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('다툼 기록'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.page,
              vertical: AppSpace.sm,
            ),
            child: Row(
              children: [
                _FilterChip(
                  label: '전체',
                  isSelected: _currentFilter == FightFilter.all,
                  onTap: () => setState(() => _currentFilter = FightFilter.all),
                ),
                const SizedBox(width: AppSpace.sm),
                _FilterChip(
                  label: '미해결',
                  isSelected: _currentFilter == FightFilter.unresolved,
                  onTap: () =>
                      setState(() => _currentFilter = FightFilter.unresolved),
                ),
                const SizedBox(width: AppSpace.sm),
                _FilterChip(
                  label: '해결됨',
                  isSelected: _currentFilter == FightFilter.resolved,
                  onTap: () =>
                      setState(() => _currentFilter = FightFilter.resolved),
                ),
              ],
            ),
          ),
        ),
      ),
      body: fightState.isLoading && fightState.fights.isEmpty
          ? Skeleton.cards()
          : fightState.error != null && fightState.fights.isEmpty
          ? ErrorState(
              message: fightState.error!,
              onRetry: () => ref.read(fightProvider.notifier).fetchFights(),
            )
          : fights.isEmpty
          ? _buildEmptyState()
          : RefreshIndicator(
              color: AppTheme.primaryColor,
              onRefresh: () async {
                await ref.read(fightProvider.notifier).fetchFights();
              },
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.page,
                  vertical: AppSpace.md,
                ),
                itemCount: fights.length,
                itemBuilder: (context, index) {
                  final fight = fights[index];
                  final isExpanded = _expandedIds.contains(fight.id);

                  return _FightCard(
                    fight: fight,
                    isExpanded: isExpanded,
                    onTap: () {
                      setState(() {
                        if (isExpanded) {
                          _expandedIds.remove(fight.id);
                        } else {
                          _expandedIds.add(fight.id);
                        }
                      });
                    },
                    onEdit: () async {
                      await context.push('/fight/write', extra: fight);
                      setState(() => _expandedIds.clear());
                    },
                    onDelete: () async {
                      final confirm = await showConfirmDialog(
                        context,
                        title: '기록 삭제',
                        message: '이 기록을 삭제할까요?',
                        confirmLabel: '삭제',
                        destructive: true,
                      );
                      if (confirm == true) {
                        await ref
                            .read(fightProvider.notifier)
                            .deleteFight(fight.id);
                      }
                    },
                  );
                },
              ),
            ),
      floatingActionButton: PressScale(
        child: FloatingActionButton(
          onPressed: () {
            context.push('/fight/write');
          },
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    String message;
    switch (_currentFilter) {
      case FightFilter.all:
        message = '아직 기록이 없어요';
      case FightFilter.unresolved:
        message = '미해결 다툼이 없어요';
      case FightFilter.resolved:
        message = '해결된 다툼이 없어요';
    }

    return EmptyState(title: message, message: '다툼을 기록하고 함께 성장해요');
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.page,
          vertical: AppSpace.sm,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppTheme.primaryColor
                : AppTheme.textHint.withValues(alpha: 0.5),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: AppType.sub,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            color: isSelected ? AppTheme.onPrimary : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _FightCard extends StatelessWidget {
  final Fight fight;
  final bool isExpanded;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _FightCard({
    required this.fight,
    required this.isExpanded,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isResolved = fight.isResolved;

    return CartoonCard(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row
              Row(
                children: [
                  // Date
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: AppTheme.textSecondary,
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text(
                    DateFormat('yyyy년 M월 d일').format(fight.date),
                    style: TextStyle(
                      fontSize: AppType.sub,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  // Resolved badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.md,
                      vertical: AppSpace.xs,
                    ),
                    decoration: BoxDecoration(
                      color: isResolved
                          ? AppTheme.successColor.withValues(alpha: 0.1)
                          : AppTheme.errorColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MoodFace(
                          moodKey: isResolved ? 'peaceful' : 'angry',
                          size: 18,
                        ),
                        const SizedBox(width: AppSpace.xs),
                        Text(
                          isResolved ? '해결됨' : '미해결',
                          style: TextStyle(
                            fontSize: AppType.caption,
                            fontWeight: FontWeight.w600,
                            color: isResolved
                                ? AppTheme.successColor
                                : AppTheme.errorColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.md),

              // Reason
              Text(
                fight.reason,
                style: const TextStyle(
                  fontSize: AppType.body,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: isExpanded ? null : 2,
                overflow: isExpanded ? null : TextOverflow.ellipsis,
              ),

              // Expanded content
              if (isExpanded) ...[
                const SizedBox(height: AppSpace.lg),
                const Divider(),
                const SizedBox(height: AppSpace.md),

                // Resolution
                if (fight.resolution != null &&
                    fight.resolution!.isNotEmpty) ...[
                  _SectionLabel(icon: Icons.handshake_outlined, label: '해결 방법'),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    fight.resolution!,
                    style: TextStyle(
                      fontSize: AppType.sub,
                      color: AppTheme.textPrimary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                ],

                // Reflection
                if (fight.reflection != null &&
                    fight.reflection!.isNotEmpty) ...[
                  _SectionLabel(
                    icon: Icons.lightbulb_outline,
                    label: '반성 / 느낀 점',
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    fight.reflection!,
                    style: TextStyle(
                      fontSize: AppType.sub,
                      color: AppTheme.textPrimary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                ],

                // Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    PressScale(
                      child: TextButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('수정'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    PressScale(
                      child: TextButton.icon(
                        onPressed: onDelete,
                        icon: const Icon(Icons.delete_outline, size: 16),
                        label: const Text('삭제'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.errorColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              // Expand indicator
              if (!isExpanded)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: Center(
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      color: AppTheme.textHint,
                      size: 20,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String label;

  const _SectionLabel({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.primaryColor),
        const SizedBox(width: AppSpace.sm),
        Text(
          label,
          style: TextStyle(
            fontSize: AppType.sub,
            fontWeight: FontWeight.w600,
            color: AppTheme.primaryColor,
          ),
        ),
      ],
    );
  }
}
