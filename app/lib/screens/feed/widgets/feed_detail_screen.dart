import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../widgets/common/content_frame.dart';
import '../../../providers/feed_provider.dart';
import 'comments_screen.dart';
import 'feed_card.dart';
import '../../../widgets/common/confirm_dialog.dart';

// ─── Feed Detail Screen (scroll through posts from grid) ───

class FeedDetailScreen extends ConsumerStatefulWidget {
  final int initialIndex;
  final void Function(Feed feed) onComment;
  final void Function(Feed feed) onDelete;

  const FeedDetailScreen({
    super.key,
    required this.initialIndex,
    required this.onComment,
    required this.onDelete,
  });

  @override
  ConsumerState<FeedDetailScreen> createState() => _FeedDetailScreenState();
}

class _FeedDetailScreenState extends ConsumerState<FeedDetailScreen> {
  late final PageController controller;

  @override
  void initState() {
    super.initState();
    controller = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final feeds = ref.watch(feedProvider).feeds;

    return Scaffold(
      appBar: AppBar(title: const Text('게시물')),
      body: PageView.builder(
        controller: controller,
        scrollDirection: Axis.vertical,
        itemCount: feeds.length,
        itemBuilder: (context, index) {
          final feed = feeds[index];
          return SingleChildScrollView(
            child: FeedCard(
              feed: feed,
              onLike: () => ref.read(feedProvider.notifier).toggleLike(feed.id),
              onComment: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ContentFrame(child: CommentsScreen(feed: feed)),
                  ),
                );
              },
              onDelete: () async {
                final ok = await showConfirmDialog(
                  context,
                  title: '게시물 삭제',
                  message: '이 게시물을 삭제할까요?',
                  confirmLabel: '삭제',
                  destructive: true,
                );
                if (!ok) return;
                await ref.read(feedProvider.notifier).deleteFeed(feed.id);
                if (context.mounted) Navigator.pop(context);
              },
            ),
          );
        },
      ),
    );
  }
}
