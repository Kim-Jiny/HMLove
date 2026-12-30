import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../models/doodle.dart';
import '../../providers/auth_provider.dart';
import '../../providers/doodle_provider.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';
import '../../widgets/common/content_frame.dart';
import 'doodle_canvas_screen.dart';

class DoodleHistoryScreen extends ConsumerStatefulWidget {
  const DoodleHistoryScreen({super.key});

  @override
  ConsumerState<DoodleHistoryScreen> createState() =>
      _DoodleHistoryScreenState();
}

class _DoodleHistoryScreenState extends ConsumerState<DoodleHistoryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    Future.microtask(() {
      if (!mounted) return;
      ref.read(doodleProvider.notifier).fetchHistory();
      ref.read(doodleProvider.notifier).fetchLatestReceived();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openCanvas() async {
    // '우리'에서도 여는 화면이라 셸 라우트 대신 바로 올린다.
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const ContentFrame(child: DoodleCanvasScreen()),
      ),
    );
    if (result == true && mounted) {
      ref.read(doodleProvider.notifier).fetchHistory();
    }
  }

  Future<void> _confirmDelete(Doodle d) async {
    final ok = await showConfirmDialog(
      context,
      title: '그림 삭제',
      message: '보낸 그림을 삭제할까요?',
      confirmLabel: '삭제',
      destructive: true,
    );
    if (ok != true) return;
    await ref.read(doodleProvider.notifier).deleteDoodle(d.id);
  }

  Future<void> _refresh() async {
    await Future.wait([
      ref.read(doodleProvider.notifier).fetchHistory(),
      ref.read(doodleProvider.notifier).fetchLatestReceived(),
    ]);
  }

  void _openViewer(Doodle d) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (_) => _DoodleViewer(doodle: d),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(doodleProvider);
    final me = ref.watch(currentUserProvider);
    final myId = me?.id ?? '';

    final received = state.doodles.where((d) => d.senderId != myId).toList();
    final sent = state.doodles.where((d) => d.senderId == myId).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('그림 보내기'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primaryColor,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.primaryColor,
          labelStyle: const TextStyle(
            fontSize: AppType.sub,
            fontWeight: FontWeight.w700,
          ),
          tabs: [
            Tab(text: '받은 그림 ${received.length}'),
            Tab(text: '보낸 그림 ${sent.length}'),
          ],
        ),
      ),
      floatingActionButton: PressScale(
        child: FloatingActionButton(
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.white,
          onPressed: _openCanvas,
          tooltip: '그림 그리기',
          child: const Icon(Icons.add_rounded, size: 30),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _DoodleGrid(
            doodles: received,
            isLoading: state.isLoading,
            kind: _DoodleListKind.received,
            onRefresh: _refresh,
            onTap: _openViewer,
            onLongPress: null, // 받은 그림은 삭제 불가
          ),
          _DoodleGrid(
            doodles: sent,
            isLoading: state.isLoading,
            kind: _DoodleListKind.sent,
            onRefresh: _refresh,
            onTap: _openViewer,
            onLongPress: _confirmDelete,
          ),
        ],
      ),
    );
  }
}

enum _DoodleListKind { received, sent }

class _DoodleGrid extends StatelessWidget {
  final List<Doodle> doodles;
  final bool isLoading;
  final _DoodleListKind kind;
  final Future<void> Function() onRefresh;
  final void Function(Doodle) onTap;
  final void Function(Doodle)? onLongPress;

  const _DoodleGrid({
    required this.doodles,
    required this.isLoading,
    required this.kind,
    required this.onRefresh,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: onRefresh,
      child: isLoading && doodles.isEmpty
          ? Skeleton.grid(columns: 2, count: 8)
          : doodles.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 120),
                _EmptyState(kind: kind),
              ],
            )
          : GridView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpace.md,
                AppSpace.md,
                AppSpace.md,
                96,
              ),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1,
              ),
              itemCount: doodles.length,
              itemBuilder: (context, i) {
                final d = doodles[i];
                return _DoodleGridTile(
                  doodle: d,
                  onTap: () => onTap(d),
                  onLongPress: onLongPress == null
                      ? null
                      : () => onLongPress!(d),
                );
              },
            ),
    );
  }
}

class _DoodleGridTile extends StatelessWidget {
  final Doodle doodle;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _DoodleGridTile({
    required this.doodle,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final dateText = DateFormat('M/d HH:mm').format(doodle.createdAt.toLocal());

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: doodle.imageUrl,
              fit: BoxFit.cover,
              placeholder: (_, _) => const SkeletonImage(),
              errorWidget: (_, _, _) => Container(
                color: AppTheme.backgroundColor,
                child: Icon(
                  Icons.broken_image_outlined,
                  color: AppTheme.textHint,
                  size: 20,
                ),
              ),
            ),
            // 하단 그라데이션 + 날짜 — 작게
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.sm,
                  AppSpace.md,
                  AppSpace.sm,
                  AppSpace.xs,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.45),
                    ],
                  ),
                ),
                child: Text(
                  dateText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppType.caption,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DoodleViewer extends StatelessWidget {
  final Doodle doodle;

  const _DoodleViewer({required this.doodle});

  @override
  Widget build(BuildContext context) {
    final dateText = DateFormat(
      'yyyy.MM.dd HH:mm',
    ).format(doodle.createdAt.toLocal());
    final sender = doodle.senderNickname.isEmpty
        ? '상대방'
        : doodle.senderNickname;
    final receiver = doodle.receiverNickname.isEmpty
        ? '상대방'
        : doodle.receiverNickname;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(AppSpace.lg),
      child: Stack(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: CachedNetworkImage(
                    imageUrl: doodle.imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => const SkeletonImage(),
                    errorWidget: (_, _, _) => Container(
                      color: const Color(0xFF1F1F1F),
                      child: const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              Text(
                '$sender → $receiver',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: AppType.sub,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                dateText,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: AppType.caption,
                ),
              ),
            ],
          ),
          Positioned(
            top: 4,
            right: 4,
            child: PressScale(
              child: IconButton(
                tooltip: '닫기',
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final _DoodleListKind kind;

  const _EmptyState({required this.kind});

  @override
  Widget build(BuildContext context) {
    final isReceived = kind == _DoodleListKind.received;
    final title = isReceived ? '아직 받은 그림이 없어요' : '아직 보낸 그림이 없어요';
    final subtitle = isReceived
        ? '상대방이 그림을 보내면 여기에 쌓여요'
        : '오른쪽 아래 + 버튼으로\n상대방에게 그림을 보내보세요!';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxxl),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isReceived ? Icons.inbox_rounded : Icons.brush_rounded,
              size: 40,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Text(
            title,
            style: const TextStyle(
              fontSize: AppType.body,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppType.sub,
              color: AppTheme.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
