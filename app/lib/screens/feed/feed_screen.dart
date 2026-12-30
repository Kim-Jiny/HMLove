import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../widgets/common/content_frame.dart';
import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../widgets/cute/motion.dart';
import '../../core/top_snackbar.dart';
import '../../widgets/cute/loader.dart';
import '../../providers/compose_provider.dart';
import '../../providers/feed_provider.dart';
import 'widgets/comments_screen.dart';
import 'widgets/feed_card.dart';
import 'widgets/feed_detail_screen.dart';
import 'widgets/grid_tile.dart';
import '../../widgets/common/unsaved_guard.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/sheet_handle.dart';
import '../../core/design_tokens.dart';
import '../../widgets/common/skeleton.dart';

class FeedScreen extends ConsumerStatefulWidget {
  /// true 면 추억 화면 안에 넣는 모양(제목·더하기 버튼 없이).
  final bool embedded;

  const FeedScreen({super.key, this.embedded = false});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen>
    with WidgetsBindingObserver {
  final _scrollController = ScrollController();
  bool _isGridView = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);

    Future.microtask(() {
      ref.read(feedProvider.notifier).fetchFeeds(refresh: true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(feedProvider.notifier).fetchFeeds(refresh: true);
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      final feedState = ref.read(feedProvider);
      if (!feedState.isLoading && feedState.hasMore) {
        ref.read(feedProvider.notifier).fetchFeeds();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImages(
    ImageSource source,
    List<String> imageUrls,
    void Function(void Function()) setModalState,
  ) async {
    final picker = ImagePicker();
    List<XFile> picked = [];

    if (source == ImageSource.gallery) {
      final remaining = 5 - imageUrls.length;
      if (remaining <= 0) return;
      picked = await picker.pickMultiImage(limit: remaining);
    } else {
      final single = await picker.pickImage(source: ImageSource.camera);
      if (single != null) picked = [single];
    }
    if (picked.isEmpty) return;

    setModalState(() => _isUploadingImages = true);
    try {
      final dio = ref.read(dioProvider);
      final formData = FormData();
      for (final file in picked) {
        formData.files.add(
          MapEntry(
            'images',
            await MultipartFile.fromFile(file.path, filename: file.name),
          ),
        );
      }
      final res = await dio.post(
        '/feed/upload',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );
      final data = res.data;
      final urls = <String>[
        if (data is Map<String, dynamic>) ...Feed.parseImageUrls(data),
        if (data is Map<String, dynamic> && data['urls'] is List)
          ...(data['urls'] as List).whereType<String>(),
        if (data is Map<String, dynamic> && data['images'] is List)
          ...(data['images'] as List).whereType<String>(),
      ].where((e) => e.isNotEmpty).toSet().toList();

      if (urls.isEmpty) {
        throw const FormatException('No uploaded image URLs in response');
      }

      setModalState(() {
        imageUrls.addAll(urls);
        _isUploadingImages = false;
      });
    } on DioException catch (e) {
      setModalState(() => _isUploadingImages = false);
      if (mounted) {
        final data = e.response?.data;
        final message = data is Map<String, dynamic>
            ? (data['message'] ?? data['error']) as String?
            : null;
        showTopSnackBar(context, message ?? '이미지 업로드에 실패했습니다', isError: true);
      }
    } catch (e) {
      setModalState(() => _isUploadingImages = false);
      if (mounted) {
        showTopSnackBar(context, '이미지 업로드에 실패했습니다', isError: true);
      }
    }
  }

  bool _isUploadingImages = false;

  Future<void> _showCreatePostSheet() async {
    final contentController = TextEditingController();
    final imageUrls = <String>[];
    _isUploadingImages = false;

    try {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        // 끌어내리기는 확인 없이 닫혀 버리므로 끈다. 바깥 터치·뒤로가기는 확인을 거친다.
        enableDrag: false,
        builder: (context) => StatefulBuilder(
          builder: (context, setModalState) => UnsavedGuard(
            isDirty: () =>
                contentController.text.trim().isNotEmpty ||
                imageUrls.isNotEmpty,
            watch: [contentController],
            child: Padding(
              padding: EdgeInsets.only(
                left: AppSpace.xl,
                right: AppSpace.xl,
                top: AppSpace.lg,
                bottom: MediaQuery.of(context).viewInsets.bottom + AppSpace.xl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SheetHandle(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '오늘의 이야기',
                        style: TextStyle(
                          fontSize: AppType.title,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      PressScale(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.xxl,
                              vertical: AppSpace.md,
                            ),
                          ),
                          onPressed: _isUploadingImages
                              ? null
                              : () async {
                                  final text = contentController.text.trim();
                                  if (text.isEmpty && imageUrls.isEmpty) return;

                                  final success = await ref
                                      .read(feedProvider.notifier)
                                      .createFeed(
                                        content: text,
                                        imageUrls: imageUrls,
                                      );

                                  if (!context.mounted) return;
                                  // 실패하면 쓴 내용을 지키기 위해 창을 닫지 않는다.
                                  if (success) {
                                    Navigator.pop(context);
                                  } else {
                                    showTopSnackBar(
                                      context,
                                      ref.read(feedProvider).error ??
                                          '피드 작성에 실패했습니다',
                                      isError: true,
                                    );
                                  }
                                },
                          child: const Text(
                            '게시',
                            style: TextStyle(fontSize: AppType.body),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.lg),
                  // Image previews
                  if (imageUrls.isNotEmpty)
                    SizedBox(
                      height: 100,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: imageUrls.length,
                        itemBuilder: (context, index) {
                          return Padding(
                            padding: const EdgeInsets.only(right: AppSpace.sm),
                            child: Stack(
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: CachedNetworkImage(
                                    imageUrl: imageUrls[index],
                                    width: 100,
                                    height: 100,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: GestureDetector(
                                    onTap: () => setModalState(
                                      () => imageUrls.removeAt(index),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(
                                        AppSpace.xxs,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.cardColor,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.close_rounded,
                                        color: AppTheme.ink,
                                        size: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  if (imageUrls.isNotEmpty) const SizedBox(height: AppSpace.md),
                  if (_isUploadingImages)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                      child: Row(
                        children: [
                          CuteLoader(size: 12),
                          SizedBox(width: AppSpace.md),
                          Text(
                            '사진을 올리는 중이에요',
                            style: TextStyle(
                              fontSize: AppType.caption,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.lg,
                      vertical: AppSpace.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: TextField(
                      controller: contentController,
                      maxLines: 5,
                      minLines: 4,
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: '오늘 있었던 일, 하고 싶은 말을 적어보세요',
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  Row(
                    children: [
                      _AttachChip(
                        icon: Icons.photo_library_rounded,
                        label: '사진',
                        onTap: _isUploadingImages || imageUrls.length >= 5
                            ? null
                            : () => _pickAndUploadImages(
                                ImageSource.gallery,
                                imageUrls,
                                setModalState,
                              ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      _AttachChip(
                        icon: Icons.camera_alt_rounded,
                        label: '카메라',
                        onTap: _isUploadingImages || imageUrls.length >= 5
                            ? null
                            : () => _pickAndUploadImages(
                                ImageSource.camera,
                                imageUrls,
                                setModalState,
                              ),
                      ),
                      const Spacer(),
                      Text(
                        '${imageUrls.length}/5',
                        style: TextStyle(
                          fontSize: AppType.caption,
                          fontWeight: FontWeight.w700,
                          color: imageUrls.length >= 5
                              ? AppTheme.errorColor
                              : AppTheme.textHint,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } finally {
      contentController.dispose();
    }
  }

  Future<void> _showDeleteConfirm(Feed feed) async {
    final ok = await showConfirmDialog(
      context,
      title: '게시물 삭제',
      message: '이 게시물을 삭제할까요?',
      confirmLabel: '삭제',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(feedProvider.notifier).deleteFeed(feed.id);
  }

  void _openFeedDetail(int initialIndex) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ContentFrame(child: FeedDetailScreen(initialIndex: initialIndex)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final feedState = ref.watch(feedProvider);
    final feeds = feedState.feeds;

    if (ref.watch(composeProvider) == ComposeRequest.post) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ref.read(composeProvider) != ComposeRequest.post) {
          return;
        }
        ref.read(composeProvider.notifier).clear();
        _showCreatePostSheet();
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: widget.embedded ? null : const Text('피드'),
        toolbarHeight: widget.embedded ? 44 : null,
        automaticallyImplyLeading: !widget.embedded,
        actions: [
          PressScale(
            child: IconButton(
              tooltip: _isGridView ? '목록으로 보기' : '모아 보기',
              icon: Icon(
                _isGridView ? Icons.view_list : Icons.grid_view_rounded,
                size: 22,
              ),
              onPressed: () => setState(() => _isGridView = !_isGridView),
            ),
          ),
        ],
      ),
      body: feeds.isEmpty && feedState.isLoading
          ? _isGridView
                ? Skeleton.grid()
                : Skeleton.feed()
          : RefreshIndicator(
              color: AppTheme.primaryColor,
              onRefresh: () async {
                await ref.read(feedProvider.notifier).fetchFeeds(refresh: true);
              },
              child: feeds.isNotEmpty
                  ? (_isGridView
                        ? _buildGridView(feeds, feedState.isLoading)
                        : _buildListView(feeds, feedState.isLoading))
                  : feedState.error != null
                  ? ErrorState(
                      message: feedState.error!,
                      onRetry: () => ref
                          .read(feedProvider.notifier)
                          .fetchFeeds(refresh: true),
                    )
                  : const EmptyState(
                      title: '아직 게시물이 없어요',
                      message: '첫 번째 이야기를 공유해 보세요!',
                    ),
            ),
      floatingActionButton: widget.embedded
          ? null
          : PressScale(
              child: FloatingActionButton(
                onPressed: _showCreatePostSheet,
                backgroundColor: AppTheme.primaryColor,
                child: Icon(Icons.add, color: AppTheme.onPrimary),
              ),
            ),
    );
  }

  Widget _buildGridView(List<Feed> feeds, bool isLoading) {
    return CustomScrollView(
      controller: _scrollController,
      // 게시물이 적어도 당겨서 새로고침할 수 있게.
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
          ),
          delegate: SliverChildBuilderDelegate((context, index) {
            final feed = feeds[index];
            return GestureDetector(
              onTap: () => _openFeedDetail(index),
              child: FeedGridTile(feed: feed),
            );
          }, childCount: feeds.length),
        ),
        if (isLoading)
          const SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(AppSpace.lg),
                child: CuteLoader(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildListView(List<Feed> feeds, bool isLoading) {
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: feeds.length + (isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == feeds.length) {
          return Skeleton.cards(count: 1, scroll: false);
        }

        final feed = feeds[index];
        return FeedCard(
          feed: feed,
          onLike: () => ref.read(feedProvider.notifier).toggleLike(feed.id),
          onComment: () => _openComments(feed),
          onDelete: () => _showDeleteConfirm(feed),
        );
      },
    );
  }

  void _openComments(Feed feed) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ContentFrame(child: CommentsScreen(feed: feed)),
      ),
    );
  }
}

/// 게시글 작성 시트의 사진/카메라 버튼.
class _AttachChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _AttachChip({required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Bouncy(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: AppTheme.primarySoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: AppTheme.primaryColor),
              const SizedBox(width: AppSpace.sm),
              Text(
                label,
                style: const TextStyle(
                  fontSize: AppType.sub,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
