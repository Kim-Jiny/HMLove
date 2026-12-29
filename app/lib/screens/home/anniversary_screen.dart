import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/top_snackbar.dart';
import '../../providers/calendar_provider.dart';
import '../../widgets/banner_ad_widget.dart';
import '../../widgets/soft_ui.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';

class AnniversaryScreen extends ConsumerStatefulWidget {
  const AnniversaryScreen({super.key});

  @override
  ConsumerState<AnniversaryScreen> createState() => _AnniversaryScreenState();
}

class _AnniversaryScreenState extends ConsumerState<AnniversaryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _autoAnniversaries = [];
  List<Map<String, dynamic>> _customAnniversaries = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchAnniversaries();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchAnniversaries() async {
    setState(() => _isLoading = true);
    try {
      final dio = ref.read(dioProvider);
      final response = await dio.get('/couple/anniversaries');
      final data = response.data as Map<String, dynamic>;

      final autoList = (data['auto'] as List<dynamic>)
          .map(
            (e) => {
              'title': e['title'] as String,
              'date': DateTime.parse(e['date'] as String),
              'type': 'auto',
              'repeatType': e['repeatType'] as String? ?? 'NONE',
            },
          )
          .toList();

      final customList = (data['custom'] as List<dynamic>)
          .map(
            (e) => {
              'id': e['id'] as String,
              'title': e['title'] as String,
              'date': DateTime.parse(e['date'] as String),
              'description': e['description'] as String?,
              'repeatType': e['repeatType'] as String? ?? 'NONE',
              'type': 'custom',
            },
          )
          .toList();

      setState(() {
        _autoAnniversaries = autoList;
        _customAnniversaries = customList;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> _getUpcoming() {
    final now = DateTime.now();
    final endOfYear = DateTime(now.year, 12, 31);

    final all = <Map<String, dynamic>>[];

    // Auto anniversaries remaining this year
    for (final a in _autoAnniversaries) {
      final date = a['date'] as DateTime;
      if (date.isAfter(now.subtract(const Duration(days: 1))) &&
          !date.isAfter(endOfYear)) {
        all.add(a);
      }
    }

    // Custom anniversaries - for YEARLY, compute this year's occurrence
    for (final a in _customAnniversaries) {
      final origDate = a['date'] as DateTime;
      final repeat = a['repeatType'] as String;

      if (repeat == 'YEARLY') {
        var thisYear = DateTime(now.year, origDate.month, origDate.day);
        if (thisYear.isBefore(now)) {
          thisYear = DateTime(now.year + 1, origDate.month, origDate.day);
        }
        if (!thisYear.isAfter(endOfYear.add(const Duration(days: 365)))) {
          all.add({...a, 'date': thisYear});
        }
      } else if (repeat == 'MONTHLY') {
        // Next monthly occurrence
        var next = DateTime(now.year, now.month, origDate.day);
        if (next.isBefore(now)) {
          next = DateTime(now.year, now.month + 1, origDate.day);
        }
        if (!next.isAfter(endOfYear)) {
          all.add({...a, 'date': next});
        }
      } else {
        final date = origDate;
        if (date.isAfter(now.subtract(const Duration(days: 1)))) {
          all.add(a);
        }
      }
    }

    all.sort(
      (a, b) => (a['date'] as DateTime).compareTo(b['date'] as DateTime),
    );
    return all;
  }

  List<Map<String, dynamic>> _getPast() {
    final now = DateTime.now();
    final all = <Map<String, dynamic>>[];

    for (final a in _autoAnniversaries) {
      final date = a['date'] as DateTime;
      if (date.isBefore(now)) {
        all.add(a);
      }
    }

    for (final a in _customAnniversaries) {
      final origDate = a['date'] as DateTime;
      final repeat = a['repeatType'] as String;

      if (repeat == 'YEARLY') {
        // Show all past yearly occurrences this year and before
        var thisYear = DateTime(now.year, origDate.month, origDate.day);
        if (thisYear.isBefore(now)) {
          all.add({...a, 'date': thisYear});
        }
      } else if (repeat == 'NONE' && origDate.isBefore(now)) {
        all.add(a);
      }
    }

    all.sort(
      (a, b) => (b['date'] as DateTime).compareTo(a['date'] as DateTime),
    );
    return all;
  }

  Future<void> _showAddAnniversary() async {
    // Capture the screen-level context before the sheet's context can be popped.
    final screenContext = context;
    final titleController = TextEditingController();
    final descController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    String repeatType = 'YEARLY';

    try {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (context) => StatefulBuilder(
          builder: (context, setModalState) => Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpace.xl,
              AppSpace.xl,
              AppSpace.xl,
              MediaQuery.of(context).viewInsets.bottom + AppSpace.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.ink.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                const Text(
                  '기념일 추가',
                  style: TextStyle(
                    fontSize: AppType.title,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpace.xl),
                TextField(
                  controller: titleController,
                  decoration: InputDecoration(
                    labelText: '기념일 이름',
                    hintText: '예: 결혼기념일, 첫 데이트',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                TextField(
                  controller: descController,
                  decoration: InputDecoration(
                    labelText: '메모 (선택)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                // Date picker
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                      builder: (context, child) => Theme(
                        data: Theme.of(context).copyWith(
                          colorScheme: Theme.of(context).colorScheme.copyWith(
                            primary: AppTheme.primaryColor,
                          ),
                        ),
                        child: child!,
                      ),
                    );
                    if (picked != null) {
                      setModalState(() => selectedDate = picked);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.lg,
                      vertical: AppSpace.lg,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 20,
                          color: AppTheme.textSecondary,
                        ),
                        const SizedBox(width: AppSpace.md),
                        Text(
                          DateFormat('yyyy년 M월 d일').format(selectedDate),
                          style: const TextStyle(fontSize: AppType.body),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                // Repeat type
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: repeatType,
                      items: const [
                        DropdownMenuItem(value: 'NONE', child: Text('반복 없음')),
                        DropdownMenuItem(value: 'YEARLY', child: Text('매년 반복')),
                        DropdownMenuItem(
                          value: 'MONTHLY',
                          child: Text('매월 반복'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setModalState(() => repeatType = v);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xl),
                SizedBox(
                  width: double.infinity,
                  child: PressScale(
                    child: ElevatedButton(
                      onPressed: () async {
                        if (titleController.text.trim().isEmpty) {
                          showTopSnackBar(
                            context,
                            '기념일 이름을 입력해주세요.',
                            isError: true,
                          );
                          return;
                        }
                        Navigator.pop(context);
                        final success = await ref
                            .read(calendarProvider.notifier)
                            .createEvent(
                              title: titleController.text.trim(),
                              date: selectedDate,
                              description: descController.text.trim().isEmpty
                                  ? null
                                  : descController.text.trim(),
                              isAnniversary: true,
                              repeatType: repeatType,
                            );
                        if (success) {
                          _fetchAnniversaries();
                          if (screenContext.mounted) {
                            showTopSnackBar(screenContext, '기념일이 추가되었습니다.');
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: AppTheme.onPrimary,
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpace.lg,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        '추가하기',
                        style: TextStyle(
                          fontSize: AppType.body,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      titleController.dispose();
      descController.dispose();
    }
  }

  Future<void> _showDeleteConfirm(Map<String, dynamic> anniversary) async {
    final id = anniversary['id'] as String?;
    if (id == null) return; // auto anniversaries can't be deleted

    // 다이얼로그 pop 후에도 유효한 화면 레벨 context (snackbar 용)
    final screenContext = context;
    final ok = await showConfirmDialog(
      context,
      title: '기념일 삭제',
      message: "'${anniversary['title']}'를 삭제할까요?",
      confirmLabel: '삭제',
      destructive: true,
    );
    if (!ok) return;
    final success = await ref.read(calendarProvider.notifier).deleteEvent(id);
    if (success) {
      _fetchAnniversaries();
      if (screenContext.mounted) {
        showTopSnackBar(screenContext, '기념일이 삭제되었습니다.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('기념일'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primaryColor,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.primaryColor,
          tabs: const [
            Tab(text: '다가오는 기념일'),
            Tab(text: '지난 기념일'),
          ],
        ),
      ),
      floatingActionButton: PressScale(
        child: FloatingActionButton(
          onPressed: _showAddAnniversary,
          backgroundColor: AppTheme.primaryColor,
          child: Icon(Icons.add, color: AppTheme.onPrimary),
        ),
      ),
      body: _isLoading
          ? Skeleton.list()
          : TabBarView(
              controller: _tabController,
              children: [_buildUpcomingList(), _buildPastList()],
            ),
    );
  }

  Widget _buildUpcomingList() {
    final upcoming = _getUpcoming();

    if (upcoming.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.celebration_outlined,
              size: 64,
              color: AppTheme.textHint,
            ),
            SizedBox(height: AppSpace.md),
            Text(
              '올해 남은 기념일이 없어요',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.md,
            AppSpace.lg,
            0,
          ),
          child: BannerAdWidget(adUnitId: AppConstants.adMobAnniversaryBanner),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchAnniversaries,
            color: AppTheme.primaryColor,
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpace.page),
              itemCount: upcoming.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
              itemBuilder: (context, index) {
                return _AnniversaryTile(
                  anniversary: upcoming[index],
                  onLongPress: upcoming[index]['type'] == 'custom'
                      ? () => _showDeleteConfirm(upcoming[index])
                      : null,
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPastList() {
    final past = _getPast();

    if (past.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history, size: 64, color: AppTheme.textHint),
            SizedBox(height: AppSpace.md),
            Text(
              '지난 기념일이 없어요',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.md,
            AppSpace.lg,
            0,
          ),
          child: BannerAdWidget(adUnitId: AppConstants.adMobAnniversaryBanner),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchAnniversaries,
            color: AppTheme.primaryColor,
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpace.page),
              itemCount: past.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
              itemBuilder: (context, index) {
                return _AnniversaryTile(
                  anniversary: past[index],
                  isPast: true,
                  onLongPress: past[index]['type'] == 'custom'
                      ? () => _showDeleteConfirm(past[index])
                      : null,
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _AnniversaryTile extends StatelessWidget {
  final Map<String, dynamic> anniversary;
  final bool isPast;
  final VoidCallback? onLongPress;

  const _AnniversaryTile({
    required this.anniversary,
    this.isPast = false,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final title = anniversary['title'] as String;
    final date = anniversary['date'] as DateTime;
    final type = anniversary['type'] as String;
    final repeatType = anniversary['repeatType'] as String? ?? 'NONE';
    final description = anniversary['description'] as String?;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDay = DateTime(date.year, date.month, date.day);
    final daysLeft = targetDay.difference(today).inDays;

    final isCustom = type == 'custom';
    final iconColor = isCustom ? AppTheme.primaryColor : AppTheme.primaryColor;
    final icon = isCustom ? Icons.favorite : Icons.celebration;

    String repeatLabel = '';
    if (repeatType == 'YEARLY') {
      repeatLabel = '매년';
    } else if (repeatType == 'MONTHLY') {
      repeatLabel = '매월';
    }

    return CartoonCard(
      child: InkWell(
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: AppType.body,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (repeatLabel.isNotEmpty) ...[
                          const SizedBox(width: AppSpace.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.sm,
                              vertical: AppSpace.xxs,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryLight.withValues(
                                alpha: 0.2,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              repeatLabel,
                              style: TextStyle(
                                fontSize: AppType.caption,
                                color: AppTheme.primaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                      DateFormat('yyyy년 M월 d일 (E)', 'ko').format(date),
                      style: TextStyle(
                        fontSize: AppType.sub,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    if (description != null && description.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.xxs),
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: AppType.caption,
                          color: AppTheme.textHint,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    isPast
                        ? (daysLeft == 0 ? '오늘' : '${-daysLeft}일 전')
                        : (daysLeft == 0 ? 'D-Day' : 'D-$daysLeft'),
                    style: TextStyle(
                      fontSize: isPast ? 14 : 18,
                      fontWeight: FontWeight.bold,
                      color: daysLeft == 0
                          ? AppTheme.primaryColor
                          : isPast
                          ? AppTheme.textSecondary
                          : AppTheme.primaryColor,
                    ),
                  ),
                  if (!isPast && daysLeft > 0)
                    Text(
                      '${date.month}/${date.day}',
                      style: TextStyle(
                        fontSize: AppType.caption,
                        color: AppTheme.textHint,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
