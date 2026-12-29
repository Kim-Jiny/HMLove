import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../core/theme.dart';
import '../../widgets/cute/motion.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/common/state_views.dart';
import '../../core/design_tokens.dart';
import '../../widgets/common/skeleton.dart';

class NotificationScreen extends ConsumerStatefulWidget {
  const NotificationScreen({super.key});

  @override
  ConsumerState<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends ConsumerState<NotificationScreen> {
  final _scrollController = ScrollController();
  bool _isLoadingMore = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(notificationProvider.notifier).fetchNotifications(refresh: true);
    });
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      final nState = ref.read(notificationProvider);
      if (nState.hasMore && !nState.isLoading && !_isLoadingMore) {
        _loadMore();
      }
    }
  }

  Future<void> _loadMore() async {
    setState(() => _isLoadingMore = true);
    try {
      await ref.read(notificationProvider.notifier).fetchNotifications();
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'feed':
        return Icons.article_outlined;
      case 'feed_like':
        return Icons.favorite_border;
      case 'feed_comment':
        return Icons.chat_bubble_outline;
      case 'letter':
        return Icons.mail_outlined;
      case 'calendar':
        return Icons.event_outlined;
      case 'mood':
        return Icons.mood_outlined;
      case 'fight':
        return Icons.flash_on_outlined;
      case 'fortune':
        return Icons.auto_awesome_outlined;
      case 'inquiry':
        return Icons.support_agent_outlined;
      case 'couple_left':
        return Icons.heart_broken_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  /// 상대가 한 일은 상대 색, 둘의 일은 섞인 색, 나머지는 내 색.
  Color _colorForType(String type) => switch (type) {
    'calendar' || 'anniversary' || 'fortune' => AppTheme.usColor,
    'inquiry' || 'couple_left' => AppTheme.textSecondary,
    _ => AppTheme.youColor,
  };

  void _onTapNotification(AppNotification notification) {
    if (!notification.isRead) {
      ref.read(notificationProvider.notifier).markRead(notification.id);
    }

    final data = notification.data;
    switch (notification.type) {
      case 'feed':
      case 'feed_like':
      case 'feed_comment':
        context.push('/feed');
        break;
      case 'letter':
        final letterId = data?['letterId'] as String?;
        if (letterId != null) {
          context.push('/letter/$letterId');
        } else {
          context.push('/letter');
        }
        break;
      case 'calendar':
        context.push('/calendar');
        break;
      case 'fortune':
        context.push('/fortune');
        break;
      case 'fight':
        context.push('/fight');
        break;
      case 'inquiry':
        context.push('/more');
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final nState = ref.watch(notificationProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('알림'),
        actions: [
          if (nState.notifications.any((n) => !n.isRead))
            PressScale(
              child: TextButton(
                onPressed: () {
                  ref.read(notificationProvider.notifier).markAllRead();
                },
                child: const Text(
                  '모두 읽음',
                  style: TextStyle(fontSize: AppType.sub),
                ),
              ),
            ),
        ],
      ),
      body: nState.notifications.isEmpty && nState.isLoading
          ? Skeleton.list()
          : nState.notifications.isEmpty
          ? RefreshIndicator(
              color: AppTheme.primaryColor,
              onRefresh: () async {
                await ref
                    .read(notificationProvider.notifier)
                    .fetchNotifications(refresh: true);
              },
              child: const EmptyState(
                title: '알림이 없어요',
                message: '새 소식이 오면 여기서 알려드릴게요',
              ),
            )
          : RefreshIndicator(
              color: AppTheme.primaryColor,
              onRefresh: () async {
                await ref
                    .read(notificationProvider.notifier)
                    .fetchNotifications(refresh: true);
              },
              child: ListView.builder(
                controller: _scrollController,
                itemCount:
                    nState.notifications.length + (_isLoadingMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == nState.notifications.length) {
                    return Skeleton.list(count: 1, scroll: false);
                  }

                  final notification = nState.notifications[index];
                  final typeColor = _colorForType(notification.type);

                  return Bouncy(
                    onTap: () => _onTapNotification(notification),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppTheme.borderColor),
                        ),
                      ),
                      margin: const EdgeInsets.symmetric(
                        horizontal: AppSpace.page,
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpace.lg,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: typeColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              _iconForType(notification.type),
                              color: typeColor,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  notification.title,
                                  style: TextStyle(
                                    fontSize: AppType.sub,
                                    fontWeight: notification.isRead
                                        ? FontWeight.w400
                                        : FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: AppSpace.xxs),
                                Text(
                                  notification.body,
                                  style: TextStyle(
                                    fontSize: AppType.sub,
                                    color: AppTheme.textSecondary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: AppSpace.xs),
                                Text(
                                  timeago.format(
                                    notification.createdAt,
                                    locale: 'ko',
                                  ),
                                  style: TextStyle(
                                    fontSize: AppType.caption,
                                    color: AppTheme.textHint,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!notification.isRead)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpace.xs,
                                left: AppSpace.sm,
                              ),
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
