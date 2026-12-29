import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../widgets/common/content_frame.dart';
import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../core/top_snackbar.dart';
import '../../widgets/cute/motion.dart';
import '../../providers/chat_provider.dart';
import '../../providers/couple_provider.dart';
import 'camera_preview_screen.dart';
import 'chat_links_screen.dart';
import 'chat_media_gallery_screen.dart';
import 'location_picker_screen.dart';
import 'minigame/minigame_select_sheet.dart';
import 'minigame/roulette_screen.dart';
import 'minigame/ladder_screen.dart';
import 'widgets/capture_preview_screen.dart';
import 'widgets/date_header.dart';
import 'widgets/message_bubble.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/sheet_handle.dart';
import '../../core/design_tokens.dart';
import '../../widgets/common/skeleton.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen>
    with WidgetsBindingObserver {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  final _searchController = TextEditingController();
  Timer? _debounceTimer;
  bool _isInitialized = false;
  bool _captureMode = false;
  bool _showAttachPanel = false;
  bool _deleteMode = false;
  final Set<String> _selectedForDelete = {};
  int? _captureStartIndex;
  int? _captureEndIndex;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    _focusNode.addListener(_onFocusChanged);
    Future.microtask(() => _initialize());
  }

  void _onFocusChanged() {
    if (_focusNode.hasFocus && _showAttachPanel) {
      setState(() => _showAttachPanel = false);
    }
  }

  Future<void> _initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    final notifier = ref.read(chatProvider.notifier);
    // MainShell이 이미 connect() 담당 — 여기선 연결 보장만
    notifier.ensureConnected();
    await notifier.fetchHistory();
    notifier.markAsRead();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 100) {
      final chatState = ref.read(chatProvider);
      if (!chatState.isLoading && chatState.hasMore) {
        ref
            .read(chatProvider.notifier)
            .fetchHistory(cursor: chatState.nextCursor);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // MainShell이 ensureConnected() 담당 — 여기선 히스토리/읽음만 처리
      final notifier = ref.read(chatProvider.notifier);
      notifier.fetchHistory();
      if (notifier.isChatScreenActive) {
        notifier.markAsRead();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _messageController.dispose();
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    _searchController.dispose();
    _debounceTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    ref.read(chatProvider.notifier).sendMessage(content: text);
    _messageController.clear();
    ref.read(chatProvider.notifier).stopTyping();
    _focusNode.requestFocus();

    // Scroll to top (newest messages are first)
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _pickAndSendImage(ImageSource source) async {
    setState(() => _showAttachPanel = false);

    final picker = ImagePicker();

    if (source == ImageSource.gallery) {
      // 다중 이미지 선택 (최대 5장)
      final pickedList = await picker.pickMultiImage(
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 80,
        limit: 5,
      );
      if (pickedList.isEmpty || !mounted) return;
      final files = pickedList.take(5).toList();
      await _uploadAndSendImages(files);
      return;
    }

    // 카메라 촬영 (단일)
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 80,
    );
    if (picked == null) return;

    if (source == ImageSource.camera && mounted) {
      final resultPath = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => CameraPreviewScreen(imagePath: picked.path),
        ),
      );
      if (resultPath == null || !mounted) return;
      await _uploadAndSendImages([XFile(resultPath)]);
      return;
    }

    if (!mounted) return;
    await _uploadAndSendImages([picked]);
  }

  Future<void> _uploadAndSendImages(List<XFile> files) async {
    showTopSnackBar(
      context,
      files.length == 1 ? '이미지 전송 중...' : '이미지 ${files.length}장 전송 중...',
      duration: const Duration(seconds: 2),
    );

    try {
      final dio = ApiClient.createDio();
      final formData = FormData();
      for (final file in files) {
        formData.files.add(
          MapEntry(
            'images',
            await MultipartFile.fromFile(file.path, filename: file.name),
          ),
        );
      }
      final response = await dio.post('/chat/upload', data: formData);
      final imageUrls = (response.data['imageUrls'] as List).cast<String>();

      ref
          .read(chatProvider.notifier)
          .sendMessage(content: '', imageUrls: imageUrls);

      Future.delayed(const Duration(milliseconds: 100), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      if (mounted) {
        showTopSnackBar(context, '이미지를 보내지 못했어요. 다시 시도해 주세요', isError: true);
      }
    }
  }

  void _toggleAttachPanel() {
    setState(() {
      _showAttachPanel = !_showAttachPanel;
      if (_showAttachPanel) {
        _focusNode.unfocus();
      }
    });
  }

  Future<void> _sendLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          showTopSnackBar(context, '위치 서비스가 꺼져있습니다. 설정에서 켜주세요.', isError: true);
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        try {
          permission = await Geolocator.requestPermission();
        } catch (_) {
          permission = LocationPermission.deniedForever;
        }
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        final goSettings = await showConfirmDialog(
          context,
          title: '위치 권한 필요',
          message: '위치 공유를 위해 설정에서 위치 권한을 허용해 주세요.',
          confirmLabel: '설정으로 이동',
        );
        if (goSettings == true) {
          await Geolocator.openAppSettings();
        }
        return;
      }

      if (mounted) {
        showTopSnackBar(
          context,
          '위치 정보를 가져오는 중...',
          duration: const Duration(seconds: 1),
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      final locationContent =
          '__LOC__:${position.latitude},${position.longitude}:내 위치';
      ref.read(chatProvider.notifier).sendMessage(content: locationContent);

      Future.delayed(const Duration(milliseconds: 100), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      if (mounted) {
        showTopSnackBar(context, '위치를 가져올 수 없어요. 다시 시도해 주세요', isError: true);
      }
    }
  }

  Future<void> _openLocationPicker() async {
    setState(() => _showAttachPanel = false);

    final result = await Navigator.push<LocationPickerResult>(
      context,
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );

    if (result == null) return;

    final locationContent =
        '__LOC__:${result.latitude},${result.longitude}:${result.label}';
    ref.read(chatProvider.notifier).sendMessage(content: locationContent);

    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _openMiniGameSelect() {
    setState(() => _showAttachPanel = false);
    MinigameSelectSheet.show(context).then((type) {
      if (type == null) return;
      switch (type) {
        case MiniGameType.roulette:
          _openRoulette();
        case MiniGameType.ladder:
          _openLadder();
      }
    });
  }

  Future<void> _openRoulette() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const ContentFrame(child: RouletteScreen()),
      ),
    );
    if (result == null || !mounted) return;

    // Inject senderName
    final currentUserId = ApiClient.getUserId() ?? '';
    final couple = ref.read(coupleProvider).couple;
    final myName =
        couple?.users
            .where((u) => u.id == currentUserId)
            .firstOrNull
            ?.nickname ??
        '';
    final content = _injectSenderName(result, myName);

    ref.read(chatProvider.notifier).sendMessage(content: content);
    _scrollToNewest();
  }

  Future<void> _openLadder() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const ContentFrame(child: LadderScreen()),
      ),
    );
    if (result == null || !mounted) return;

    final currentUserId = ApiClient.getUserId() ?? '';
    final couple = ref.read(coupleProvider).couple;
    final myName =
        couple?.users
            .where((u) => u.id == currentUserId)
            .firstOrNull
            ?.nickname ??
        '';
    final content = _injectSenderName(result, myName);

    ref.read(chatProvider.notifier).sendMessage(content: content);
    _scrollToNewest();
  }

  String _injectSenderName(String gameResult, String senderName) {
    // Insert senderName into the JSON payload
    final colonIdx = gameResult.indexOf(':');
    if (colonIdx < 0) return gameResult;
    final prefix = gameResult.substring(0, colonIdx + 1);
    final jsonStr = gameResult.substring(colonIdx + 1);
    try {
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      map['senderName'] = senderName;
      return '$prefix${jsonEncode(map)}';
    } catch (_) {
      return gameResult;
    }
  }

  void _scrollToNewest() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showChatMenu() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            ListTile(
              leading: const Icon(Icons.search),
              title: const Text('검색하기'),
              onTap: () {
                Navigator.pop(context);
                _openSearch();
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('사진/영상 모아보기'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const ContentFrame(child: ChatMediaGalleryScreen()),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.link),
              title: const Text('링크 모아보기'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const ContentFrame(child: ChatLinksScreen()),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpace.sm),
          ],
        ),
      ),
    );
  }

  void _onCaptureTap(int index) {
    setState(() {
      if (_captureStartIndex == null) {
        _captureStartIndex = index;
        _captureEndIndex = index;
      } else {
        _captureEndIndex = index;
        // start <= end 보장
        if (_captureStartIndex! > _captureEndIndex!) {
          final tmp = _captureStartIndex;
          _captureStartIndex = _captureEndIndex;
          _captureEndIndex = tmp;
        }
      }
    });
  }

  bool _isInCaptureRange(int index) {
    if (_captureStartIndex == null) return false;
    final end = _captureEndIndex ?? _captureStartIndex!;
    final lo = _captureStartIndex! < end ? _captureStartIndex! : end;
    final hi = _captureStartIndex! > end ? _captureStartIndex! : end;
    return index >= lo && index <= hi;
  }

  Future<void> _doCaptureAndSave() async {
    if (_captureStartIndex == null) return;

    final messages = ref.read(chatProvider).messages;
    final currentUserId = ApiClient.getUserId() ?? '';
    final start = _captureStartIndex!;
    final end = _captureEndIndex ?? start;
    final lo = start < end ? start : end;
    final hi = start > end ? start : end;

    // reverse list이므로 lo=최신, hi=오래된 → reversed로 시간순 정렬
    final selected = messages.sublist(lo, hi + 1).reversed.toList();

    final captured = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CapturePreviewScreen(
          messages: selected,
          currentUserId: currentUserId,
        ),
      ),
    );

    setState(() {
      _captureMode = false;
      _captureStartIndex = null;
      _captureEndIndex = null;
    });

    if (captured == true && mounted) {
      showTopSnackBar(context, '캡처가 저장되었습니다');
    }
  }

  void _openSearch() {
    ref.read(chatProvider.notifier).enterSearchMode();
  }

  PreferredSizeWidget _buildSearchAppBar(ChatState chatState) {
    return AppBar(
      leading: PressScale(
        child: IconButton(
          tooltip: '뒤로',
          icon: const Icon(Icons.arrow_back),
          onPressed: _exitSearch,
        ),
      ),
      title: TextField(
        controller: _searchController,
        autofocus: true,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _executeSearch(),
        onChanged: _onSearchChanged,
        style: const TextStyle(fontSize: AppType.body),
        decoration: const InputDecoration(
          hintText: '메시지 검색...',
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
      actions: [
        if (chatState.isSearching)
          const Padding(
            padding: EdgeInsets.all(AppSpace.lg),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else if (chatState.searchResults.isNotEmpty) ...[
          Center(
            child: Text(
              '${chatState.currentSearchIndex + 1}/${chatState.searchResults.length}',
              style: TextStyle(
                fontSize: AppType.sub,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          PressScale(
            child: IconButton(
              tooltip: '이전 검색 결과',
              icon: const Icon(Icons.keyboard_arrow_up),
              onPressed: () async {
                final idx = await ref
                    .read(chatProvider.notifier)
                    .nextSearchResult();
                _scrollToTarget(idx);
              },
            ),
          ),
          PressScale(
            child: IconButton(
              tooltip: '다음 검색 결과',
              icon: const Icon(Icons.keyboard_arrow_down),
              onPressed: () async {
                final idx = await ref
                    .read(chatProvider.notifier)
                    .prevSearchResult();
                _scrollToTarget(idx);
              },
            ),
          ),
        ] else if (_searchController.text.isNotEmpty && !chatState.isSearching)
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: Text(
                '0건',
                style: TextStyle(
                  fontSize: AppType.sub,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _onSearchChanged(String text) {
    _debounceTimer?.cancel();
    if (text.trim().isEmpty) {
      ref.read(chatProvider.notifier).searchMessages('');
      return;
    }
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _executeSearch();
    });
  }

  Future<void> _executeSearch() async {
    final text = _searchController.text.trim();
    if (text.isEmpty) return;
    await ref.read(chatProvider.notifier).searchMessages(text);
    final results = ref.read(chatProvider).searchResults;
    if (results.isNotEmpty) {
      final idx = await ref
          .read(chatProvider.notifier)
          .jumpToMessage(results.first.id);
      _scrollToTarget(idx);
    }
  }

  void _exitSearch() {
    _searchController.clear();
    _debounceTimer?.cancel();
    ref.read(chatProvider.notifier).exitSearchMode();
  }

  void _scrollToTarget(int targetIndex) {
    // 리스트 교체 전 스크롤 리셋 (위로 튀는 현상 방지)
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final maxOffset = _scrollController.position.maxScrollExtent;
      final estimatedOffset = (targetIndex * 72.0).clamp(0.0, maxOffset);
      _scrollController.jumpTo(estimatedOffset);
    });
  }

  void _onLongPressMessage(ChatMessage message, bool isMe) {
    final actions = <Widget>[];

    // 복사 (모든 메시지)
    if (message.content.isNotEmpty) {
      actions.add(
        ListTile(
          leading: const Icon(Icons.copy),
          title: const Text('복사'),
          onTap: () {
            Clipboard.setData(ClipboardData(text: message.content));
            Navigator.pop(context);
            showTopSnackBar(
              context,
              '메시지가 복사되었습니다',
              duration: const Duration(seconds: 1),
            );
          },
        ),
      );
    }

    // 수정/삭제 (내 메시지만)
    if (isMe) {
      if (message.content.isNotEmpty &&
          !message.content.startsWith('__GAME_')) {
        actions.add(
          ListTile(
            leading: const Icon(Icons.edit),
            title: const Text('수정'),
            onTap: () {
              Navigator.pop(context);
              _showEditDialog(message);
            },
          ),
        );
      }
      actions.add(
        ListTile(
          leading: Icon(Icons.delete_outline, color: AppTheme.errorColor),
          title: Text('삭제', style: TextStyle(color: AppTheme.errorColor)),
          onTap: () {
            Navigator.pop(context);
            setState(() {
              _deleteMode = true;
              _selectedForDelete.clear();
              _selectedForDelete.add(message.id);
            });
          },
        ),
      );
    }

    if (actions.isEmpty) return;

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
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
            ...actions,
            const SizedBox(height: AppSpace.sm),
          ],
        ),
      ),
    );
  }

  void _showEditDialog(ChatMessage message) {
    final editController = TextEditingController(text: message.content);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('메시지 수정'),
        content: TextField(
          controller: editController,
          maxLines: 5,
          minLines: 1,
          autofocus: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: '수정할 내용을 입력하세요',
          ),
        ),
        actions: [
          PressScale(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소'),
            ),
          ),
          PressScale(
            child: TextButton(
              onPressed: () {
                final newContent = editController.text.trim();
                if (newContent.isNotEmpty && newContent != message.content) {
                  ref
                      .read(chatProvider.notifier)
                      .editMessage(messageId: message.id, content: newContent);
                }
                Navigator.pop(context);
              },
              child: const Text('수정'),
            ),
          ),
        ],
      ),
    );
  }

  void _exitDeleteMode() {
    setState(() {
      _deleteMode = false;
      _selectedForDelete.clear();
    });
  }

  void _toggleDeleteSelection(ChatMessage message, bool isMe) {
    if (!isMe) return; // 내 메시지만 선택 가능
    setState(() {
      if (_selectedForDelete.contains(message.id)) {
        _selectedForDelete.remove(message.id);
        if (_selectedForDelete.isEmpty) _deleteMode = false;
      } else {
        _selectedForDelete.add(message.id);
      }
    });
  }

  Future<void> _confirmDeleteSelected() async {
    if (_selectedForDelete.isEmpty) return;
    final count = _selectedForDelete.length;
    final ok = await showConfirmDialog(
      context,
      title: '메시지 삭제',
      message: '$count개의 메시지를 삭제할까요?',
      confirmLabel: '삭제',
      destructive: true,
    );
    if (!ok || !mounted) return;
    for (final id in _selectedForDelete) {
      ref.read(chatProvider.notifier).deleteMessage(messageId: id);
    }
    _exitDeleteMode();
  }

  void _onTextChanged(String text) {
    if (text.isNotEmpty) {
      ref.read(chatProvider.notifier).startTyping();
    } else {
      ref.read(chatProvider.notifier).stopTyping();
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatProvider);
    final messages = chatState.messages;
    final currentUserId = ApiClient.getUserId() ?? '';
    final isPartnerTyping = ref.watch(isPartnerTypingProvider);
    final isPartnerOnline = ref.watch(isPartnerOnlineProvider);
    final coupleState = ref.watch(coupleProvider);
    final partnerName =
        coupleState.couple?.getPartner(currentUserId)?.nickname ?? '채팅';

    return Scaffold(
      appBar: _deleteMode
          ? AppBar(
              leading: PressScale(
                child: IconButton(
                  tooltip: '닫기',
                  icon: const Icon(Icons.close),
                  onPressed: _exitDeleteMode,
                ),
              ),
              title: Text(
                '${_selectedForDelete.length}개 선택됨',
                style: const TextStyle(fontSize: AppType.body),
              ),
              actions: [
                PressScale(
                  child: TextButton(
                    onPressed: _selectedForDelete.isNotEmpty
                        ? _confirmDeleteSelected
                        : null,
                    child: Text(
                      '삭제 (${_selectedForDelete.length})',
                      style: TextStyle(
                        color: AppTheme.errorColor,
                        fontWeight: FontWeight.bold,
                        fontSize: AppType.body,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : _captureMode
          ? AppBar(
              leading: PressScale(
                child: IconButton(
                  tooltip: '닫기',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _captureMode = false;
                    _captureStartIndex = null;
                    _captureEndIndex = null;
                  }),
                ),
              ),
              title: Text(
                _captureStartIndex == null
                    ? '시작 메시지를 선택하세요'
                    : _captureEndIndex == _captureStartIndex
                    ? '끝 메시지를 선택하세요'
                    : '캡처 범위 선택됨',
                style: const TextStyle(fontSize: AppType.body),
              ),
              actions: [
                if (_captureStartIndex != null &&
                    _captureEndIndex != null &&
                    _captureEndIndex != _captureStartIndex)
                  PressScale(
                    child: TextButton(
                      onPressed: _doCaptureAndSave,
                      child: const Text(
                        '캡처',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: AppType.body,
                        ),
                      ),
                    ),
                  ),
              ],
            )
          : chatState.isSearchMode
          ? _buildSearchAppBar(chatState)
          : AppBar(
              title: Column(
                children: [
                  Text(partnerName),
                  if (!chatState.isConnected)
                    Text(
                      '연결 중…',
                      style: TextStyle(
                        fontSize: AppType.caption,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.normal,
                      ),
                    )
                  else if (isPartnerOnline)
                    Text(
                      '온라인',
                      style: TextStyle(
                        fontSize: AppType.caption,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.normal,
                      ),
                    ),
                ],
              ),
              actions: [
                PressScale(
                  child: IconButton(
                    tooltip: '채팅 메뉴',
                    icon: const Icon(Icons.more_vert),
                    onPressed: _showChatMenu,
                  ),
                ),
              ],
            ),
      body: Column(
        children: [
          // Messages List
          Expanded(
            child: messages.isEmpty && chatState.isLoading
                ? Skeleton.chat()
                : messages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 64,
                          color: AppTheme.textHint,
                        ),
                        SizedBox(height: AppSpace.lg),
                        Text(
                          '아직 메시지가 없어요',
                          style: TextStyle(
                            fontSize: AppType.body,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        SizedBox(height: AppSpace.xs),
                        Text(
                          '첫 메시지를 보내보세요!',
                          style: TextStyle(
                            fontSize: AppType.sub,
                            color: AppTheme.textHint,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.page,
                      vertical: AppSpace.sm,
                    ),
                    itemCount: messages.length + (chatState.isLoading ? 1 : 0),
                    itemBuilder: (context, index) {
                      // Loading indicator at the end (oldest messages)
                      if (index == messages.length) {
                        return Skeleton.chat(count: 3);
                      }

                      final message = messages[index];
                      final isMe = message.senderId == currentUserId;

                      // Show date separator
                      final showDateHeader =
                          index == messages.length - 1 ||
                          !_isSameDay(
                            messages[index + 1].createdAt,
                            message.createdAt,
                          );

                      final isCaptureSelected =
                          _captureMode && _isInCaptureRange(index);
                      final isHighlighted =
                          chatState.isSearchMode &&
                          message.id == chatState.highlightedMessageId;
                      final isDeleteSelected =
                          _deleteMode &&
                          _selectedForDelete.contains(message.id);

                      return GestureDetector(
                        onTap: _captureMode
                            ? () => _onCaptureTap(index)
                            : _deleteMode
                            ? () => _toggleDeleteSelection(message, isMe)
                            : null,
                        child: Container(
                          color: isCaptureSelected
                              ? AppTheme.primaryColor.withValues(alpha: 0.1)
                              : isDeleteSelected
                              ? AppTheme.errorColor.withValues(alpha: 0.08)
                              : isHighlighted
                              ? Colors.amber.withValues(alpha: 0.25)
                              : null,
                          child: Row(
                            children: [
                              if (_deleteMode)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: AppSpace.sm,
                                  ),
                                  child: isMe
                                      ? Icon(
                                          isDeleteSelected
                                              ? Icons.check_circle
                                              : Icons.radio_button_unchecked,
                                          color: isDeleteSelected
                                              ? AppTheme.errorColor
                                              : AppTheme.textHint,
                                          size: 22,
                                        )
                                      : const SizedBox(width: AppSpace.xxl),
                                ),
                              Expanded(
                                child: Column(
                                  children: [
                                    if (showDateHeader)
                                      DateHeader(date: message.createdAt),
                                    MessageBubble(
                                      message: message,
                                      isMe: isMe,
                                      interactive:
                                          !_captureMode && !_deleteMode,
                                      onLongPress: (_captureMode || _deleteMode)
                                          ? null
                                          : () => _onLongPressMessage(
                                              message,
                                              isMe,
                                            ),
                                      onRetry:
                                          message.status == MessageStatus.failed
                                          ? () => ref
                                                .read(chatProvider.notifier)
                                                .retryMessage(message.id)
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Typing indicator
          if (isPartnerTyping && !chatState.isSearchMode)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.xl,
                vertical: AppSpace.xs,
              ),
              alignment: Alignment.centerLeft,
              child: Text(
                '상대방이 입력 중...',
                style: TextStyle(
                  fontSize: AppType.caption,
                  color: AppTheme.textHint,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),

          // Error banner
          if (chatState.error != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.lg,
                vertical: AppSpace.sm,
              ),
              color: AppTheme.errorColor.withValues(alpha: 0.12),
              child: Text(
                chatState.error!,
                style: TextStyle(
                  fontSize: AppType.caption,
                  color: AppTheme.errorColor,
                ),
              ),
            ),

          // Input area (hidden in search/delete mode)
          if (!chatState.isSearchMode && !_deleteMode)
            Column(
              children: [
                Container(
                  padding: EdgeInsets.only(
                    left: AppSpace.md,
                    right: AppSpace.sm,
                    top: AppSpace.sm,
                    bottom: _showAttachPanel
                        ? AppSpace.sm
                        : MediaQuery.of(context).padding.bottom + AppSpace.sm,
                  ),
                  decoration: BoxDecoration(color: AppTheme.backgroundColor),
                  child: Row(
                    children: [
                      PressScale(
                        child: IconButton(
                          tooltip: '첨부',
                          icon: AnimatedRotation(
                            turns: _showAttachPanel ? 0.125 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: Icon(
                              Icons.add,
                              color: _showAttachPanel
                                  ? AppTheme.primaryColor
                                  : AppTheme.textSecondary,
                              size: 28,
                            ),
                          ),
                          onPressed: _toggleAttachPanel,
                        ),
                      ),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppTheme.softOutline,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: TextField(
                            controller: _messageController,
                            focusNode: _focusNode,
                            maxLines: 4,
                            minLines: 1,
                            textInputAction: TextInputAction.newline,
                            onChanged: _onTextChanged,
                            decoration: const InputDecoration(
                              hintText: '메시지 보내기',
                              // 바깥 컨테이너가 테두리를 그리므로 테마 테두리를 모두 끈다.
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: AppSpace.lg,
                                vertical: AppSpace.md,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpace.xs),
                      PressScale(
                        child: IconButton(
                          tooltip: '보내기',
                          icon: Icon(
                            Icons.send_rounded,
                            color: AppTheme.primaryColor,
                          ),
                          onPressed: _sendMessage,
                        ),
                      ),
                    ],
                  ),
                ),
                // Attach panel
                if (_showAttachPanel)
                  Container(
                    padding: EdgeInsets.only(
                      left: 0,
                      right: 0,
                      top: AppSpace.lg,
                      bottom:
                          MediaQuery.of(context).padding.bottom + AppSpace.lg,
                    ),
                    decoration: BoxDecoration(color: AppTheme.cardColor),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _AttachButtonExpanded(
                              icon: Icons.photo_library,
                              label: '사진',
                              color: AppTheme.mint,
                              onTap: () =>
                                  _pickAndSendImage(ImageSource.gallery),
                            ),
                            _AttachButtonExpanded(
                              icon: Icons.camera_alt,
                              label: '카메라',
                              color: AppTheme.sky,
                              onTap: () =>
                                  _pickAndSendImage(ImageSource.camera),
                            ),
                            _AttachButtonExpanded(
                              icon: Icons.my_location,
                              label: '내 위치',
                              color: AppTheme.peach,
                              onTap: () {
                                setState(() => _showAttachPanel = false);
                                _sendLocation();
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.lg),
                        Row(
                          children: [
                            _AttachButtonExpanded(
                              icon: Icons.map_outlined,
                              label: '지도',
                              color: AppTheme.primaryColor,
                              onTap: _openLocationPicker,
                            ),
                            _AttachButtonExpanded(
                              icon: Icons.screenshot_outlined,
                              label: '캡처',
                              color: AppTheme.lavender,
                              onTap: () {
                                setState(() {
                                  _showAttachPanel = false;
                                  _captureMode = true;
                                });
                              },
                            ),
                            _AttachButtonExpanded(
                              icon: Icons.casino,
                              label: '미니게임',
                              color: AppTheme.lavender,
                              onTap: _openMiniGameSelect,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}

class _AttachButtonExpanded extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _AttachButtonExpanded({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Bouncy(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              label,
              style: TextStyle(
                fontSize: AppType.caption,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
