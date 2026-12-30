import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../core/top_snackbar.dart';
import '../../providers/inquiry_provider.dart';
import '../../widgets/cute/sticker.dart';
import '../../widgets/soft_ui.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';

class InquiryScreen extends ConsumerStatefulWidget {
  const InquiryScreen({super.key});

  @override
  ConsumerState<InquiryScreen> createState() => _InquiryScreenState();
}

class _InquiryScreenState extends ConsumerState<InquiryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('문의하기'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primaryColor,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.primaryColor,
          tabs: const [
            Tab(text: '새 문의'),
            Tab(text: '내 문의 내역'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _InquiryForm(
            onSubmitted: () {
              _tabController.animateTo(1);
            },
          ),
          const _InquiryList(),
        ],
      ),
    );
  }
}

// ===== 문의 작성 폼 =====
class _InquiryForm extends ConsumerStatefulWidget {
  final VoidCallback onSubmitted;
  const _InquiryForm({required this.onSubmitted});

  @override
  ConsumerState<_InquiryForm> createState() => _InquiryFormState();
}

class _InquiryFormState extends ConsumerState<_InquiryForm> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  String _category = 'bug';
  bool _isSubmitting = false;
  String _deviceInfo = '';
  String _appVersion = '';

  final _categories = [
    {'value': 'bug', 'label': '버그 신고', 'icon': Icons.bug_report},
    {'value': 'feature', 'label': '기능 건의', 'icon': Icons.lightbulb_outline},
    {'value': 'account', 'label': '계정 문의', 'icon': Icons.person_outline},
    {'value': 'other', 'label': '기타', 'icon': Icons.help_outline},
  ];

  @override
  void initState() {
    super.initState();
    _loadDeviceInfo();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _loadDeviceInfo() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final deviceInfo = DeviceInfoPlugin();

      String model = '';
      String os = '';

      if (Platform.isAndroid) {
        final info = await deviceInfo.androidInfo;
        model = '${info.brand} ${info.model}';
        os = 'Android ${info.version.release} (SDK ${info.version.sdkInt})';
      } else if (Platform.isIOS) {
        final info = await deviceInfo.iosInfo;
        model = '${info.name} (${info.utsname.machine})';
        os = '${info.systemName} ${info.systemVersion}';
      }

      if (mounted) {
        setState(() {
          _appVersion = '${packageInfo.version}+${packageInfo.buildNumber}';
          _deviceInfo = '$model | $os';
        });
      }
    } catch (_) {}
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (title.isEmpty) {
      showTopSnackBar(context, '제목을 입력해주세요', isError: true);
      return;
    }
    if (content.isEmpty) {
      showTopSnackBar(context, '내용을 입력해주세요', isError: true);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final devicePlugin = DeviceInfoPlugin();
      String? deviceModel;
      String? osVersion;

      if (Platform.isAndroid) {
        final info = await devicePlugin.androidInfo;
        deviceModel = '${info.brand} ${info.model}';
        osVersion =
            'Android ${info.version.release} (SDK ${info.version.sdkInt})';
      } else if (Platform.isIOS) {
        final info = await devicePlugin.iosInfo;
        deviceModel = '${info.name} (${info.utsname.machine})';
        osVersion = '${info.systemName} ${info.systemVersion}';
      }

      final packageInfo = await PackageInfo.fromPlatform();

      final dio = ref.read(dioProvider);
      await dio.post(
        '/inquiry',
        data: {
          'category': _category,
          'title': title,
          'content': content,
          'appVersion': '${packageInfo.version}+${packageInfo.buildNumber}',
          'deviceModel': deviceModel,
          'osVersion': osVersion,
        },
      );

      if (mounted) {
        _titleController.clear();
        _contentController.clear();
        showTopSnackBar(context, '문의가 접수되었습니다');
        widget.onSubmitted();
      }
    } catch (e) {
      if (mounted) {
        showTopSnackBar(context, '문의 접수에 실패했습니다', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 카테고리 선택
          const Text(
            '문의 유형',
            style: TextStyle(
              fontSize: AppType.body,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _categories.map((cat) {
              final selected = _category == cat['value'];
              return ChoiceChip(
                avatar: Icon(
                  cat['icon'] as IconData,
                  size: 18,
                  color: selected ? AppTheme.onPrimary : AppTheme.textSecondary,
                ),
                label: Text(cat['label'] as String),
                selected: selected,
                selectedColor: AppTheme.primaryColor,
                labelStyle: TextStyle(
                  color: selected ? AppTheme.onPrimary : AppTheme.textPrimary,
                  fontSize: AppType.sub,
                ),
                onSelected: (_) =>
                    setState(() => _category = cat['value'] as String),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpace.xxl),

          // 제목
          const Text(
            '제목',
            style: TextStyle(
              fontSize: AppType.body,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(hintText: '문의 제목을 입력하세요'),
            maxLength: 100,
          ),
          const SizedBox(height: AppSpace.lg),

          // 내용
          const Text(
            '내용',
            style: TextStyle(
              fontSize: AppType.body,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          TextField(
            controller: _contentController,
            decoration: const InputDecoration(
              hintText: '문의 내용을 자세히 입력해주세요',
              alignLabelWithHint: true,
            ),
            maxLines: 6,
            maxLength: 2000,
          ),
          const SizedBox(height: AppSpace.md),

          // 디바이스 정보 표시
          if (_deviceInfo.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(
                color: AppTheme.butterSoft,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '자동 수집 정보',
                    style: TextStyle(
                      fontSize: AppType.caption,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    '앱 버전: $_appVersion',
                    style: TextStyle(
                      fontSize: AppType.caption,
                      color: AppTheme.textHint,
                    ),
                  ),
                  const SizedBox(height: AppSpace.xxs),
                  Text(
                    '기기: $_deviceInfo',
                    style: TextStyle(
                      fontSize: AppType.caption,
                      color: AppTheme.textHint,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpace.xxl),

          // 제출 버튼
          SizedBox(
            width: double.infinity,
            height: 50,
            child: PressScale(
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.onPrimary,
                        ),
                      )
                    : const Text('문의 접수'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ===== 문의 내역 리스트 =====
class _InquiryList extends ConsumerStatefulWidget {
  const _InquiryList();

  @override
  ConsumerState<_InquiryList> createState() => _InquiryListState();
}

class _InquiryListState extends ConsumerState<_InquiryList> {
  List<dynamic> _inquiries = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final dio = ref.read(dioProvider);
      final res = await dio.get('/inquiry');
      if (mounted) {
        setState(() {
          _inquiries = res.data['inquiries'] as List;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'PENDING':
        return AppTheme.peach;
      case 'IN_PROGRESS':
        return AppTheme.sky;
      case 'RESOLVED':
        return AppTheme.successColor;
      case 'CLOSED':
        return AppTheme.textHint;
      default:
        return AppTheme.textHint;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'PENDING':
        return '접수됨';
      case 'IN_PROGRESS':
        return '처리 중';
      case 'RESOLVED':
        return '답변 완료';
      case 'CLOSED':
        return '종료';
      default:
        return status;
    }
  }

  String _categoryLabel(String cat) {
    switch (cat) {
      case 'bug':
        return '버그';
      case 'feature':
        return '건의';
      case 'account':
        return '계정';
      default:
        return '기타';
    }
  }

  void _showDetail(Map<String, dynamic> inq) {
    // 답변이 있고 읽지 않은 경우 읽음 처리
    if (inq['adminReply'] != null && inq['isReplyRead'] == false) {
      final dio = ref.read(dioProvider);
      dio
          .patch('/inquiry/${inq['id']}/read')
          .then((_) {
            ref.read(unreadInquiryCountProvider.notifier).fetch();
          })
          .catchError((_) {});
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(AppSpace.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpace.xl),
                  decoration: BoxDecoration(
                    color: AppTheme.borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // 상태 뱃지 + 카테고리
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.md,
                      vertical: AppSpace.xs,
                    ),
                    decoration: BoxDecoration(
                      color: _statusColor(inq['status']).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _statusLabel(inq['status']),
                      style: TextStyle(
                        fontSize: AppType.caption,
                        fontWeight: FontWeight.w600,
                        color: _statusColor(inq['status']),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.md,
                      vertical: AppSpace.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.lavenderSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _categoryLabel(inq['category'] ?? ''),
                      style: TextStyle(
                        fontSize: AppType.caption,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.lg),
              // 제목
              Text(
                inq['title'] ?? '',
                style: const TextStyle(
                  fontSize: AppType.title,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                _formatDate(inq['createdAt']),
                style: TextStyle(
                  fontSize: AppType.caption,
                  color: AppTheme.textHint,
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              const Divider(),
              const SizedBox(height: AppSpace.md),
              // 내용
              Text(
                inq['content'] ?? '',
                style: const TextStyle(fontSize: AppType.sub, height: 1.6),
              ),
              // 관리자 답변
              if (inq['adminReply'] != null) ...[
                const SizedBox(height: AppSpace.xxl),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpace.lg),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.primaryColor.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.support_agent,
                            size: 18,
                            color: AppTheme.primaryColor,
                          ),
                          SizedBox(width: AppSpace.sm),
                          Text(
                            '관리자 답변',
                            style: TextStyle(
                              fontSize: AppType.sub,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.md),
                      Text(
                        inq['adminReply'],
                        style: const TextStyle(
                          fontSize: AppType.sub,
                          height: 1.6,
                        ),
                      ),
                      if (inq['repliedAt'] != null) ...[
                        const SizedBox(height: AppSpace.sm),
                        Text(
                          _formatDate(inq['repliedAt']),
                          style: TextStyle(
                            fontSize: AppType.caption,
                            color: AppTheme.textHint,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.xxxl),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '';
    final d = DateTime.tryParse(dateStr);
    if (d == null) return '';
    return '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Skeleton.cards();
    }

    if (_inquiries.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Sticker(StickerKind.gift, size: 72),
            const SizedBox(height: AppSpace.md),
            Text(
              '문의 내역이 없습니다',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              '궁금한 점은 언제든 남겨주세요',
              style: TextStyle(
                fontSize: AppType.caption,
                color: AppTheme.textHint,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpace.page),
        itemCount: _inquiries.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
        itemBuilder: (context, index) {
          final inq = _inquiries[index] as Map<String, dynamic>;
          return CartoonCard(
            child: InkWell(
              onTap: () => _showDetail(inq),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.lg),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpace.sm,
                                  vertical: AppSpace.xxs,
                                ),
                                decoration: BoxDecoration(
                                  color: _statusColor(
                                    inq['status'],
                                  ).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _statusLabel(inq['status']),
                                  style: TextStyle(
                                    fontSize: AppType.caption,
                                    fontWeight: FontWeight.w600,
                                    color: _statusColor(inq['status']),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpace.sm),
                              Text(
                                _categoryLabel(inq['category'] ?? ''),
                                style: TextStyle(
                                  fontSize: AppType.caption,
                                  color: AppTheme.textHint,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Text(
                            inq['title'] ?? '',
                            style: const TextStyle(
                              fontSize: AppType.body,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            _formatDate(inq['createdAt']),
                            style: TextStyle(
                              fontSize: AppType.caption,
                              color: AppTheme.textHint,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (inq['adminReply'] != null)
                      Icon(
                        Icons.chat_bubble,
                        size: 18,
                        color: AppTheme.primaryColor,
                      ),
                    const SizedBox(width: AppSpace.xs),
                    Icon(
                      Icons.chevron_right,
                      color: AppTheme.textHint,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
