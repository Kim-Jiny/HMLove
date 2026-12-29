import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../models/diary_entry.dart';
import '../../providers/auth_provider.dart';
import '../../providers/compose_provider.dart';
import '../../providers/diary_provider.dart';
import '../../providers/feed_provider.dart';
import '../../providers/letter_provider.dart';
import '../../widgets/common/content_frame.dart';
import '../../widgets/common/state_views.dart';
import '../diary/diary_screen.dart';
import '../feed/feed_screen.dart';
import '../feed/widgets/feed_detail_screen.dart';
import '../letter/letter_list_screen.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';

/// 추억: 사진·일기·편지를 시간 순서 하나로 모아 본다.
class MemoriesScreen extends ConsumerStatefulWidget {
  const MemoriesScreen({super.key});

  @override
  ConsumerState<MemoriesScreen> createState() => _MemoriesScreenState();
}

class _MemoriesScreenState extends ConsumerState<MemoriesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 더하기에서 '사진이나 글'을 고르면 작성창이 있는 사진 탭으로 옮긴다.
    if (ref.watch(composeProvider) == ComposeRequest.post) {
      _tabs.index = 1;
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('추억'),
        actions: [
          PressScale(
            child: IconButton(
              tooltip: '포토맵',
              icon: const Icon(Icons.map_outlined),
              onPressed: () => context.push('/photo-map'),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
        ],
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppTheme.textPrimary,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.textPrimary,
          dividerColor: AppTheme.borderColor,
          labelStyle: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: AppType.sub,
            fontWeight: FontWeight.w700,
          ),
          tabs: const [
            Tab(text: '전체'),
            Tab(text: '사진'),
            Tab(text: '일기'),
            Tab(text: '편지'),
          ],
        ),
      ),
      body: MediaQuery.removePadding(
        context: context,
        removeTop: true,
        child: TabBarView(
          controller: _tabs,
          children: [
            const _Timeline(),
            const FeedScreen(embedded: true),
            const DiaryScreen(embedded: true),
            const LetterListScreen(embedded: true),
          ],
        ),
      ),
    );
  }
}

class _Memory {
  final DateTime at;
  final String authorId;
  final String label;
  final String text;
  final String? imageUrl;
  final VoidCallback onTap;

  const _Memory({
    required this.at,
    required this.authorId,
    required this.label,
    required this.text,
    required this.onTap,
    this.imageUrl,
  });
}

class _Timeline extends ConsumerStatefulWidget {
  const _Timeline();

  @override
  ConsumerState<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends ConsumerState<_Timeline> {
  @override
  void initState() {
    super.initState();
    Future.microtask(_refresh);
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final diary = ref.read(diaryProvider.notifier);
    await Future.wait([
      ref.read(feedProvider.notifier).fetchFeeds(refresh: true),
      diary.fetch(DiaryScope.shared),
      diary.fetch(DiaryScope.mine),
      ref.read(letterProvider.notifier).fetchLetters(),
    ]);
  }

  bool _onScroll(ScrollNotification n) {
    final feed = ref.read(feedProvider);
    if (n.metrics.extentAfter < 300 && feed.hasMore && !feed.isLoading) {
      ref.read(feedProvider.notifier).fetchFeeds();
    }
    return false;
  }

  void _push(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ContentFrame(child: screen)),
    );
  }

  void _openFeed(String feedId) {
    final index = ref
        .read(feedProvider)
        .feeds
        .indexWhere((f) => f.id == feedId);
    if (index < 0) return;
    _push(FeedDetailScreen(initialIndex: index));
  }

  List<_Memory> _merge() {
    final feed = ref.watch(feedProvider);
    final diary = ref.watch(diaryProvider);
    final letters = ref.watch(letterProvider).letters;

    final items = <_Memory>[
      for (final f in feed.feeds)
        _Memory(
          at: f.createdAt.toLocal(),
          authorId: f.authorId,
          label: f.authorNickname ?? '',
          text: f.content,
          imageUrl: f.imageUrls.isEmpty ? null : f.imageUrls.first,
          onTap: () => _openFeed(f.id),
        ),
      for (final d in [
        ...diary.of(DiaryScope.shared),
        ...diary.of(DiaryScope.mine),
      ])
        _Memory(
          at: d.entryDate,
          authorId: d.authorId,
          label: d.kind == DiaryKind.private
              ? '나만 보는 일기'
              : '${d.authorName}의 교환일기',
          text: d.content,
          onTap: () => _push(DiaryEntryScreen(entry: d)),
        ),
      for (final l in letters.where((l) => l.isDelivered))
        _Memory(
          at: l.deliveryDate.toLocal(),
          authorId: l.writerId,
          label: '${l.writerNickname ?? ''}의 편지',
          text: l.title,
          onTap: () => context.push('/letter/${l.id}'),
        ),
    ]..sort((a, b) => b.at.compareTo(a.at));

    // 사진을 다 불러오기 전에는 불러온 범위 안의 것만 보여야 순서가 뒤섞이지 않는다.
    if (feed.hasMore && feed.feeds.isNotEmpty) {
      final oldest = feed.feeds.last.createdAt.toLocal();
      items.removeWhere((m) => m.at.isBefore(oldest));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final items = _merge();
    final loading = ref.watch(feedProvider).isLoading;
    final error = ref.watch(feedProvider).error;
    final myId = ref.watch(currentUserProvider)?.id;

    if (items.isEmpty && loading) return Skeleton.feed();

    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _refresh,
      child: items.isEmpty
          ? (error != null
                ? ErrorState(message: error, onRetry: _refresh)
                : const EmptyState(
                    title: '아직 남긴 추억이 없어요',
                    message: '가운데 더하기로 사진, 일기, 편지를 남겨보세요.',
                  ))
          : NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.md,
                  AppSpace.page,
                  AppSpace.xxl,
                ),
                itemCount: items.length,
                itemBuilder: (_, i) =>
                    _MemoryTile(items[i], mine: items[i].authorId == myId),
              ),
            ),
    );
  }
}

class _MemoryTile extends StatelessWidget {
  final _Memory memory;
  final bool mine;
  const _MemoryTile(this.memory, {required this.mine});

  @override
  Widget build(BuildContext context) {
    final color = mine ? AppTheme.primaryColor : AppTheme.youColor;
    final soft = mine ? AppTheme.primarySoft : AppTheme.youSoft;
    final image = memory.imageUrl;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xl),
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: memory.onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Text(
                      memory.label,
                      style: TextStyle(
                        fontSize: AppType.sub,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    DateFormat('yyyy.MM.dd').format(memory.at),
                    style: TextStyle(
                      fontSize: AppType.caption,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              if (image != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: CachedNetworkImage(
                      imageUrl: image,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => const SkeletonImage(),
                      errorWidget: (_, _, _) => ColoredBox(
                        color: AppTheme.cardColor,
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: AppTheme.textHint,
                        ),
                      ),
                    ),
                  ),
                ),
                if (memory.text.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    memory.text,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppType.sub, height: 1.6),
                  ),
                ],
              ] else
                Container(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  decoration: AppTheme.cardDecoration(color: soft),
                  child: Text(
                    memory.text,
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppType.sub, height: 1.7),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
