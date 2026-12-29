import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../providers/chat_provider.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';

class ChatSearchScreen extends StatefulWidget {
  const ChatSearchScreen({super.key});

  @override
  State<ChatSearchScreen> createState() => _ChatSearchScreenState();
}

class _ChatSearchScreenState extends State<ChatSearchScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _dio = ApiClient.createDio();

  List<ChatMessage> _results = [];
  bool _isLoading = false;
  String? _nextCursor;
  bool _hasMore = true;
  String _lastQuery = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isLoading &&
        _hasMore) {
      _search(loadMore: true);
    }
  }

  Future<void> _search({bool loadMore = false}) async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    if (_isLoading) return;

    if (!loadMore) {
      _lastQuery = query;
      _results = [];
      _nextCursor = null;
      _hasMore = true;
    }

    setState(() => _isLoading = true);

    try {
      final params = <String, dynamic>{
        'q': _lastQuery,
        'limit': 20,
        if (_nextCursor != null) 'cursor': _nextCursor,
      };

      final response = await _dio.get('/chat/search', queryParameters: params);
      if (!mounted) return;
      final data = response.data as Map<String, dynamic>;
      final messages = (data['messages'] as List)
          .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
          .toList();
      final cursor = data['nextCursor'] as String?;

      setState(() {
        _results = loadMore ? [..._results, ...messages] : messages;
        _nextCursor = cursor;
        _hasMore = cursor != null;
        _isLoading = false;
      });
    } on DioException {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = ApiClient.getUserId() ?? '';

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: const InputDecoration(
            hintText: '메시지 검색...',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
        actions: [
          PressScale(
            child: IconButton(
              tooltip: '검색',
              icon: const Icon(Icons.search),
              onPressed: () => _search(),
            ),
          ),
        ],
      ),
      body: _results.isEmpty && !_isLoading
          ? Center(
              child: Text(
                _lastQuery.isEmpty ? '검색어를 입력하세요' : '검색 결과가 없습니다',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: AppType.body,
                ),
              ),
            )
          : ListView.builder(
              controller: _scrollController,
              itemCount: _results.length + (_isLoading ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _results.length) {
                  return Skeleton.list(count: 1, scroll: false);
                }

                final msg = _results[index];
                final isMe = msg.senderId == currentUserId;
                final name = isMe ? '나' : (msg.senderNickname ?? '상대방');

                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isMe
                        ? AppTheme.primaryColor
                        : AppTheme.lavenderSoft,
                    radius: 18,
                    child: Text(
                      name.isNotEmpty ? name.characters.first : '?',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: AppType.sub,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    msg.content,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppType.sub),
                  ),
                  subtitle: Text(
                    '$name · ${DateFormat('M/d a h:mm', 'ko').format(msg.createdAt)}',
                    style: TextStyle(
                      fontSize: AppType.caption,
                      color: AppTheme.textHint,
                    ),
                  ),
                );
              },
            ),
    );
  }
}
