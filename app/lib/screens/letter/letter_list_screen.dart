import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../providers/letter_provider.dart';
import '../../widgets/soft_ui.dart';
import '../../widgets/common/state_views.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';

class LetterListScreen extends ConsumerStatefulWidget {
  /// true 면 추억 화면 안에 넣는 모양(제목 없이 탭만).
  final bool embedded;

  const LetterListScreen({super.key, this.embedded = false});

  @override
  ConsumerState<LetterListScreen> createState() => _LetterListScreenState();
}

class _LetterListScreenState extends ConsumerState<LetterListScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    Future.microtask(() {
      ref.read(letterProvider.notifier).fetchLetters();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final letterState = ref.watch(letterProvider);
    final currentUserId = ApiClient.getUserId();
    final allLetters = letterState.letters;

    // 보낸 편지: 내가 쓴 모든 편지 (SCHEDULED 포함)
    final sentLetters = allLetters
        .where((l) => l.writerId == currentUserId)
        .toList();

    // 받은 편지: 배달 완료된 편지만
    final receivedLetters = allLetters
        .where((l) => l.receiverId == currentUserId && l.isDelivered)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: widget.embedded ? null : const Text('편지함'),
        toolbarHeight: widget.embedded ? 0 : null,
        automaticallyImplyLeading: !widget.embedded,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.primaryColor,
          labelColor: AppTheme.primaryColor,
          unselectedLabelColor: AppTheme.textSecondary,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: AppType.sub,
          ),
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.send_outlined, size: 16),
                  const SizedBox(width: AppSpace.sm),
                  const Text('보낸 편지'),
                  if (sentLetters.isNotEmpty) ...[
                    const SizedBox(width: AppSpace.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.sm,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${sentLetters.length}',
                        style: TextStyle(
                          fontSize: AppType.caption,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.inbox_outlined, size: 16),
                  const SizedBox(width: AppSpace.sm),
                  const Text('받은 편지'),
                  if (receivedLetters.isNotEmpty) ...[
                    const SizedBox(width: AppSpace.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.sm,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${receivedLetters.length}',
                        style: TextStyle(
                          fontSize: AppType.caption,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: letterState.isLoading && letterState.letters.isEmpty
          ? Skeleton.cards()
          : letterState.error != null && letterState.letters.isEmpty
          ? ErrorState(
              message: letterState.error!,
              onRetry: () => ref.read(letterProvider.notifier).fetchLetters(),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                // Sent letters tab
                _LetterListTab(
                  letters: sentLetters,
                  isSent: true,
                  emptyMessage: '아직 보낸 편지가 없어요',
                  emptySubMessage: '소중한 마음을 편지로 전해보세요',
                  onRefresh: () async {
                    await ref.read(letterProvider.notifier).fetchLetters();
                  },
                ),
                // Received letters tab
                _LetterListTab(
                  letters: receivedLetters,
                  isSent: false,
                  emptyMessage: '아직 받은 편지가 없어요',
                  emptySubMessage: '편지가 도착하면 여기에 표시됩니다',
                  onRefresh: () async {
                    await ref.read(letterProvider.notifier).fetchLetters();
                  },
                ),
              ],
            ),
      floatingActionButton: widget.embedded
          ? null
          : PressScale(
              child: FloatingActionButton(
                onPressed: () {
                  context.push('/letter/write');
                },
                child: const Icon(Icons.edit),
              ),
            ),
    );
  }
}

class _LetterListTab extends StatelessWidget {
  final List<Letter> letters;
  final bool isSent;
  final String emptyMessage;
  final String emptySubMessage;
  final Future<void> Function() onRefresh;

  const _LetterListTab({
    required this.letters,
    required this.isSent,
    required this.emptyMessage,
    required this.emptySubMessage,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    if (letters.isEmpty) {
      return RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: onRefresh,
        child: EmptyState(title: emptyMessage, message: emptySubMessage),
      );
    }

    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.page,
          vertical: AppSpace.md,
        ),
        itemCount: letters.length,
        itemBuilder: (context, index) {
          final letter = letters[index];
          return _LetterCard(letter: letter, isSent: isSent);
        },
      ),
    );
  }
}

class _LetterCard extends StatelessWidget {
  final Letter letter;
  final bool isSent;

  const _LetterCard({required this.letter, required this.isSent});

  Color _getStatusColor(String status) {
    switch (status) {
      case 'DRAFT':
        return AppTheme.textSecondary;
      case 'SCHEDULED':
        return AppTheme.warningColor;
      case 'DELIVERED':
        return AppTheme.successColor;
      default:
        return AppTheme.textHint;
    }
  }

  String _getStatusLabel(String status) {
    switch (status) {
      case 'DRAFT':
        return '임시저장';
      case 'SCHEDULED':
        return '발송 예정';
      case 'DELIVERED':
        return '전달됨';
      default:
        return '알 수 없음';
    }
  }

  IconData _getEnvelopeIcon() {
    if (!isSent) {
      final isRead = letter.isRead;
      return isRead ? Icons.drafts_outlined : Icons.mark_email_unread_outlined;
    }
    // Sent letter
    if (letter.isScheduled) {
      return Icons.schedule_send_outlined;
    }
    return Icons.send_outlined;
  }

  String? _getDdayText() {
    if (!letter.isScheduled) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final delivery = DateTime(
      letter.deliveryDate.year,
      letter.deliveryDate.month,
      letter.deliveryDate.day,
    );
    final diff = delivery.difference(today).inDays;
    if (diff <= 0) return 'D-Day';
    return 'D-$diff';
  }

  @override
  Widget build(BuildContext context) {
    final status = letter.status;
    final isUnreadDelivered = !isSent && letter.isDelivered && !letter.isRead;
    final ddayText = isSent ? _getDdayText() : null;

    return CartoonCard(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      child: InkWell(
        onTap: () {
          if (isSent && !letter.isDelivered) {
            context.push('/letter/write', extra: letter);
          } else {
            context.push('/letter/${letter.id}');
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.lg),
          decoration: isUnreadDelivered
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.primaryColor, width: 1.5),
                )
              : null,
          child: Row(
            children: [
              // Envelope icon
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: letter.isScheduled
                      ? AppTheme.warningColor.withValues(alpha: 0.1)
                      : isUnreadDelivered
                      ? AppTheme.primaryColor.withValues(alpha: 0.1)
                      : AppTheme.primaryLight.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _getEnvelopeIcon(),
                  color: letter.isScheduled
                      ? AppTheme.warningColor
                      : isUnreadDelivered
                      ? AppTheme.primaryColor
                      : AppTheme.textSecondary,
                  size: 24,
                ),
              ),
              const SizedBox(width: AppSpace.lg),

              // Title and date
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      letter.title,
                      style: TextStyle(
                        fontSize: AppType.body,
                        fontWeight: isUnreadDelivered
                            ? FontWeight.bold
                            : FontWeight.w500,
                        color: AppTheme.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Row(
                      children: [
                        Text(
                          DateFormat(
                            'yyyy년 M월 d일 HH:mm',
                          ).format(letter.deliveryDate.toLocal()),
                          style: TextStyle(
                            fontSize: AppType.caption,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        if (ddayText != null) ...[
                          const SizedBox(width: AppSpace.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.sm,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.warningColor.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              ddayText,
                              style: TextStyle(
                                fontSize: AppType.caption,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.warningColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // Status badge
              if (isUnreadDelivered) ...[
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(right: AppSpace.sm),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.md,
                  vertical: AppSpace.xs,
                ),
                decoration: BoxDecoration(
                  color: _getStatusColor(status).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _getStatusLabel(status),
                  style: TextStyle(
                    fontSize: AppType.caption,
                    fontWeight: FontWeight.w600,
                    color: _getStatusColor(status),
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
