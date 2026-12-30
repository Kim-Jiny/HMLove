import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../widgets/common/content_frame.dart';
import '../../core/mood_emojis.dart';
import '../../core/theme.dart';
import '../../models/diary_entry.dart';
import '../../providers/auth_provider.dart';
import '../../providers/diary_provider.dart';
import '../../widgets/cute/mood_face.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/soft_ui.dart';
import 'diary_write_screen.dart';
import '../../widgets/common/state_views.dart';
import '../../core/design_tokens.dart';
import '../../widgets/common/skeleton.dart';

class DiaryScreen extends ConsumerStatefulWidget {
  /// true 면 추억 화면 안에 넣는 모양(제목 없이 탭만).
  final bool embedded;

  const DiaryScreen({super.key, this.embedded = false});

  @override
  ConsumerState<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends ConsumerState<DiaryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)
    ..addListener(() => setState(() {}));

  static const _scopes = [DiaryScope.shared, DiaryScope.mine];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      for (final s in _scopes) {
        ref.read(diaryProvider.notifier).fetch(s);
      }
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _write([DiaryEntry? existing]) {
    final kind =
        existing?.kind ??
        (_tabs.index == 1 ? DiaryKind.private : DiaryKind.shared);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ContentFrame(
          child: DiaryWriteScreen(kind: kind, existing: existing),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(diaryProvider);
    final myId = ref.watch(currentUserProvider)?.id;
    return Scaffold(
      appBar: AppBar(
        title: widget.embedded ? null : const Text('일기'),
        toolbarHeight: widget.embedded ? 0 : null,
        automaticallyImplyLeading: !widget.embedded,
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppTheme.primaryColor,
          indicatorColor: AppTheme.primaryColor,
          unselectedLabelColor: AppTheme.textSecondary,
          tabs: const [
            Tab(text: '교환일기'),
            Tab(text: '내 일기'),
          ],
        ),
      ),
      floatingActionButton: widget.embedded
          ? null
          : PressScale(
              child: FloatingActionButton.extended(
                onPressed: () => _write(),
                backgroundColor: AppTheme.primaryColor,
                icon: Icon(Icons.edit_rounded, color: AppTheme.onPrimary),
                label: Text(
                  '쓰기',
                  style: TextStyle(
                    color: AppTheme.onPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
      body: TabBarView(
        controller: _tabs,
        children: [
          for (final scope in _scopes)
            _DiaryList(
              scope: scope,
              entries: state.of(scope),
              loading: state.loading.contains(scope),
              error: state.error,
              myId: myId,
              onTap: (e) => e.authorId == myId ? _write(e) : null,
            ),
        ],
      ),
    );
  }
}

/// 일기 한 편 보기. 추억에서 눌러 들어온다. 내 일기는 누르면 고친다.
class DiaryEntryScreen extends ConsumerWidget {
  final DiaryEntry entry;
  const DiaryEntryScreen({super.key, required this.entry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(diaryProvider);
    // 고치거나 지운 내용이 바로 보이게 목록에서 다시 찾는다.
    final current = [
      ...state.of(DiaryScope.shared),
      ...state.of(DiaryScope.mine),
    ].where((e) => e.id == entry.id).firstOrNull;
    final mine = entry.authorId == ref.watch(currentUserProvider)?.id;

    return Scaffold(
      appBar: AppBar(
        title: Text(entry.kind == DiaryKind.private ? '나만 보는 일기' : '교환일기'),
      ),
      body: current == null
          ? const EmptyState(title: '지워진 일기예요', message: '')
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: _DiaryCard(
                entry: current,
                mine: mine,
                showAuthor: current.kind != DiaryKind.private,
                expanded: true,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ContentFrame(
                      child: DiaryWriteScreen(
                        kind: current.kind,
                        existing: current,
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _DiaryList extends ConsumerWidget {
  final DiaryScope scope;
  final List<DiaryEntry> entries;
  final bool loading;
  final String? error;
  final String? myId;
  final void Function(DiaryEntry) onTap;

  const _DiaryList({
    required this.scope,
    required this.entries,
    required this.loading,
    required this.error,
    required this.myId,
    required this.onTap,
  });

  String get _emptyTitle => switch (scope) {
    DiaryScope.shared => '아직 교환일기가 비어 있어요',
    DiaryScope.mine => '나만 볼 수 있는 일기장이에요',
  };

  String get _emptyText => switch (scope) {
    DiaryScope.shared => '먼저 한 장 써 볼까요?\n순서 상관없이 언제든 쓸 수 있어요',
    DiaryScope.mine => '오늘 하루를 편하게 적어 보세요',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (loading && entries.isEmpty) return Skeleton.cards(height: 120);
    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: () => ref.read(diaryProvider.notifier).fetch(scope),
      child: entries.isEmpty
          ? (error != null
                ? ErrorState(
                    message: error!,
                    onRetry: () =>
                        ref.read(diaryProvider.notifier).fetch(scope),
                  )
                : EmptyState(title: _emptyTitle, message: _emptyText))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(0, AppSpace.sm, 0, 96),
              itemCount: entries.length,
              itemBuilder: (_, i) => FadeSlideIn(
                index: i.clamp(0, 6),
                child: _DiaryCard(
                  entry: entries[i],
                  mine: entries[i].authorId == myId,
                  showAuthor: scope != DiaryScope.mine,
                  onTap: () => onTap(entries[i]),
                ),
              ),
            ),
    );
  }
}

class _DiaryCard extends StatelessWidget {
  final DiaryEntry entry;
  final bool mine;
  final bool showAuthor;
  final VoidCallback onTap;

  /// true 면 본문을 자르지 않는다.
  final bool expanded;
  const _DiaryCard({
    required this.entry,
    required this.mine,
    required this.showAuthor,
    required this.onTap,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    return Bouncy(
      onTap: mine ? onTap : null,
      pressedScale: 0.98,
      child: CartoonCard(
        color: AppTheme.paperColor,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (entry.mood != null) ...[
                    MoodFace(moodKey: entry.mood, size: 34),
                    const SizedBox(width: AppSpace.md),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat(
                            'yyyy.MM.dd (E)',
                            'ko',
                          ).format(entry.entryDate),
                          style: const TextStyle(
                            fontSize: AppType.sub,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (showAuthor || entry.mood != null)
                          Text(
                            [
                              if (showAuthor) entry.authorName,
                              if (entry.mood != null)
                                moodLabels[entry.mood] ?? '',
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: AppType.caption,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              Text(
                entry.content,
                maxLines: expanded ? null : 8,
                overflow: expanded ? null : TextOverflow.ellipsis,
                style: const TextStyle(fontSize: AppType.body, height: 1.8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
