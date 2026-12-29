import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../widgets/common/content_frame.dart';
import '../../widgets/cute/mood_face.dart';
import '../../core/theme.dart';
import '../../core/top_snackbar.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/mission_provider.dart';
import 'widgets/device_calendar_settings_sheet.dart';
import '../../widgets/soft_ui.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../providers/auth_provider.dart';
import '../../providers/compose_provider.dart';
import 'widgets/next_anniversary_banner.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  bool _suppressBackgroundResize = false;

  @override
  void initState() {
    super.initState();
    _selectedDay = DateTime.now();

    Future.microtask(() async {
      final yearMonth = DateFormat('yyyy-MM').format(_focusedDay);
      ref.read(calendarProvider.notifier).fetchEvents(yearMonth);
      ref.read(calendarProvider.notifier).selectDay(_selectedDay!);
      ref.read(missionProvider.notifier).fetchCalendarMissions(yearMonth);
      // 공휴일 오버레이 최초 부트스트랩 (1회만 권한 자동 요청).
      await ref.read(calendarProvider.notifier).bootstrapHolidayOverlay();
    });
  }

  List<CalendarEvent> _getEventsForDay(DateTime day) {
    final calendarState = ref.read(calendarProvider);
    return calendarState.getEventsForDay(day);
  }

  Color _ownerColor(CalendarEvent e, String? myId) => switch (e.eventType) {
    'holiday' => AppTheme.errorColor,
    'anniversary' => AppTheme.usColor,
    'device' => AppTheme.primaryColor,
    _ when e.createdBy == null => AppTheme.usColor,
    _ when e.createdBy == myId => AppTheme.primaryColor,
    _ => AppTheme.youColor,
  };

  Widget _buildDot(Color color) {
    return Container(
      width: 6,
      height: 6,
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  Widget _buildLegend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpace.xs),
        Text(
          label,
          style: TextStyle(
            fontSize: AppType.caption,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }

  void _onPageChanged(DateTime focusedDay) {
    _focusedDay = focusedDay;
    final yearMonth = DateFormat('yyyy-MM').format(focusedDay);
    ref.read(calendarProvider.notifier).fetchEvents(yearMonth);
    ref.read(missionProvider.notifier).fetchCalendarMissions(yearMonth);
  }

  void _showDeviceCalendarSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DeviceCalendarSettingsSheet(
        notifier: ref.read(calendarProvider.notifier),
        isEnabled: ref.read(calendarProvider).deviceCalendarEnabled,
        onChanged: () {
          // 설정 변경 후 이벤트 다시 가져오기
          final yearMonth = DateFormat('yyyy-MM').format(_focusedDay);
          ref.read(calendarProvider.notifier).fetchEvents(yearMonth);
        },
      ),
    );
  }

  void _showEventDetail(CalendarEvent event) {
    final isUserEvent =
        !event.isAuto &&
        event.eventType != 'feed' &&
        event.eventType != 'device' &&
        event.eventType != 'holiday';

    showModalBottomSheet(
      context: context,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.lg,
          AppSpace.page,
          AppSpace.xxxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.ink.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.xl),
            Row(
              children: [
                Expanded(
                  child: Text(
                    event.title,
                    style: const TextStyle(
                      fontSize: AppType.title,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (event.isAuto)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.sm,
                      vertical: AppSpace.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '자동',
                      style: TextStyle(
                        fontSize: AppType.caption,
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            _detailRow(
              Icons.calendar_today,
              DateFormat('yyyy년 M월 d일 (E)', 'ko_KR').format(event.date),
            ),
            if (event.description != null && event.description!.isNotEmpty)
              _detailRow(Icons.notes, event.description!),
            if (event.repeatType != null && event.repeatType != 'NONE')
              _detailRow(
                Icons.repeat,
                event.repeatType == 'YEARLY' ? '매년 반복' : '매월 반복',
              ),
            if (event.eventType == 'feed')
              _detailRow(Icons.photo_library, '피드 게시물'),
            if (event.isAnniversary && !event.isAuto)
              _detailRow(Icons.favorite, '기념일'),
            if (isUserEvent) ...[
              const SizedBox(height: AppSpace.lg),
              const Divider(),
              const SizedBox(height: AppSpace.sm),
              Row(
                children: [
                  Expanded(
                    child: PressScale(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _showEditEventDialog(event);
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('수정'),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: PressScale(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _showDeleteConfirm(event);
                        },
                        icon: Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: AppTheme.errorColor,
                        ),
                        label: Text(
                          '삭제',
                          style: TextStyle(color: AppTheme.errorColor),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppTheme.errorColor),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.textSecondary),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: AppType.sub)),
          ),
        ],
      ),
    );
  }

  Future<void> _showDeleteConfirm(CalendarEvent event) async {
    final ok = await showConfirmDialog(
      context,
      title: '일정 삭제',
      message: "'${event.title}' 일정을 삭제할까요?",
      confirmLabel: '삭제',
      destructive: true,
    );
    if (!ok) return;
    final success = await ref
        .read(calendarProvider.notifier)
        .deleteEvent(event.id);
    if (!mounted) return;
    showTopSnackBar(
      context,
      success ? '일정이 삭제되었습니다' : '일정 삭제에 실패했습니다',
      isError: !success,
    );
  }

  Future<void> _showEditEventDialog(CalendarEvent event) async {
    final titleController = TextEditingController(text: event.title);
    final descriptionController = TextEditingController(
      text: event.description ?? '',
    );
    bool isAnniversary = event.isAnniversary;
    String repeatType = event.repeatType ?? 'NONE';
    bool isSubmitting = false;
    final outerContext = context;

    try {
      await showDialog(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) {
            final bottomInset = MediaQuery.of(context).viewInsets.bottom;
            return AnimatedPadding(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(bottom: bottomInset),
              child: AlertDialog(
                scrollable: true,
                title: const Text(
                  '일정 수정',
                  style: TextStyle(
                    fontSize: AppType.title,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: titleController,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: '제목',
                          hintText: '일정 제목을 입력하세요',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: '설명 (선택)',
                          hintText: '일정에 대한 설명을 입력하세요',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      Row(
                        children: [
                          const Text('날짜: '),
                          Text(
                            DateFormat('yyyy년 M월 d일').format(event.date),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.sm),
                      CheckboxListTile(
                        value: isAnniversary,
                        onChanged: (v) =>
                            setDialogState(() => isAnniversary = v ?? false),
                        title: const Text(
                          '기념일로 표시',
                          style: TextStyle(fontSize: AppType.sub),
                        ),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: repeatType,
                        decoration: const InputDecoration(
                          labelText: '반복',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'NONE', child: Text('반복 없음')),
                          DropdownMenuItem(value: 'YEARLY', child: Text('매년')),
                          DropdownMenuItem(value: 'MONTHLY', child: Text('매월')),
                        ],
                        onChanged: (v) =>
                            setDialogState(() => repeatType = v ?? 'NONE'),
                      ),
                    ],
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
                    child: FilledButton(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final title = titleController.text.trim();
                              if (title.isEmpty) return;

                              setDialogState(() => isSubmitting = true);

                              final success = await ref
                                  .read(calendarProvider.notifier)
                                  .updateEvent(
                                    id: event.id,
                                    title: title,
                                    description:
                                        descriptionController.text
                                            .trim()
                                            .isEmpty
                                        ? null
                                        : descriptionController.text.trim(),
                                    isAnniversary: isAnniversary,
                                    repeatType: repeatType,
                                  );

                              if (context.mounted) {
                                Navigator.pop(context);
                                if (success) {
                                  showTopSnackBar(outerContext, '일정이 수정되었습니다');
                                } else {
                                  final error = ref
                                      .read(calendarProvider)
                                      .error;
                                  showTopSnackBar(
                                    outerContext,
                                    error ?? '일정 수정에 실패했습니다',
                                    isError: true,
                                  );
                                }
                              }
                            },
                      child: isSubmitting
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.onPrimary,
                              ),
                            )
                          : const Text('수정'),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    } finally {
      titleController.dispose();
      descriptionController.dispose();
    }
  }

  Future<void> _showCreateEventDialog() async {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    bool isAnniversary = false;
    String repeatType = 'NONE';
    bool isSubmitting = false;
    final outerContext = context;

    if (mounted) {
      setState(() => _suppressBackgroundResize = true);
    }

    try {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) {
            final bottomInset = MediaQuery.of(context).viewInsets.bottom;
            return SafeArea(
              child: AnimatedPadding(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                padding: EdgeInsets.only(bottom: bottomInset),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    AppSpace.lg,
                    AppSpace.page,
                    AppSpace.xxl,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppTheme.ink.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.xl),
                      const Text(
                        '새 일정',
                        style: TextStyle(
                          fontSize: AppType.title,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSpace.lg),
                      TextField(
                        controller: titleController,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: '제목',
                          hintText: '일정 제목을 입력하세요',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: '설명 (선택)',
                          hintText: '일정에 대한 설명을 입력하세요',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      Row(
                        children: [
                          const Text('날짜: '),
                          Text(
                            _selectedDay != null
                                ? DateFormat(
                                    'yyyy년 M월 d일',
                                  ).format(_selectedDay!)
                                : '선택 안 됨',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.sm),
                      CheckboxListTile(
                        value: isAnniversary,
                        onChanged: (v) =>
                            setDialogState(() => isAnniversary = v ?? false),
                        title: const Text(
                          '기념일로 표시',
                          style: TextStyle(fontSize: AppType.sub),
                        ),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: repeatType,
                        decoration: const InputDecoration(
                          labelText: '반복',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'NONE', child: Text('반복 없음')),
                          DropdownMenuItem(value: 'YEARLY', child: Text('매년')),
                          DropdownMenuItem(value: 'MONTHLY', child: Text('매월')),
                        ],
                        onChanged: (v) =>
                            setDialogState(() => repeatType = v ?? 'NONE'),
                      ),
                      const SizedBox(height: AppSpace.xl),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: PressScale(
                                child: OutlinedButton(
                                  onPressed: () => Navigator.pop(context),
                                  style: OutlinedButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text('취소'),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: PressScale(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: isSubmitting
                                      ? null
                                      : () async {
                                          final title = titleController.text
                                              .trim();
                                          if (title.isEmpty) return;

                                          setDialogState(
                                            () => isSubmitting = true,
                                          );

                                          final date =
                                              _selectedDay ?? DateTime.now();
                                          final success = await ref
                                              .read(calendarProvider.notifier)
                                              .createEvent(
                                                title: title,
                                                date: date,
                                                description:
                                                    descriptionController.text
                                                        .trim()
                                                        .isEmpty
                                                    ? null
                                                    : descriptionController.text
                                                          .trim(),
                                                isAnniversary: isAnniversary,
                                                repeatType: repeatType,
                                              );

                                          if (context.mounted) {
                                            Navigator.pop(context);
                                            if (success) {
                                              showTopSnackBar(
                                                outerContext,
                                                '일정이 추가되었습니다',
                                              );
                                            } else {
                                              final error = ref
                                                  .read(calendarProvider)
                                                  .error;
                                              showTopSnackBar(
                                                outerContext,
                                                error ?? '일정 추가에 실패했습니다',
                                                isError: true,
                                              );
                                            }
                                          }
                                        },
                                  child: isSubmitting
                                      ? SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppTheme.onPrimary,
                                          ),
                                        )
                                      : const Text('추가'),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    } finally {
      titleController.dispose();
      descriptionController.dispose();
    }

    if (mounted) {
      setState(() => _suppressBackgroundResize = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final calendarState = ref.watch(calendarProvider);
    final selectedEvents = ref.watch(selectedDayEventsProvider);
    final missionCompletedDates = ref.watch(missionProvider).completedDates;

    if (ref.watch(composeProvider) == ComposeRequest.event) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ref.read(composeProvider) != ComposeRequest.event) {
          return;
        }
        ref.read(composeProvider.notifier).clear();
        _showCreateEventDialog();
      });
    }

    return Scaffold(
      resizeToAvoidBottomInset: !_suppressBackgroundResize,
      appBar: AppBar(
        title: const Text('일정'),
        actions: [
          PressScale(
            child: TextButton(
              onPressed: () => context.push('/wishlist'),
              child: const Text('위시'),
            ),
          ),
          PressScale(
            child: IconButton(
              icon: Icon(
                Icons.edit_calendar_outlined,
                color: calendarState.deviceCalendarEnabled
                    ? AppTheme.primaryColor
                    : null,
              ),
              tooltip: '기기 캘린더 연동',
              onPressed: _showDeviceCalendarSettings,
            ),
          ),
        ],
      ),
      body: _arrange(
        WideLayout.isTwoPane(context),
        month: [
          const NextAnniversaryBanner(),
          // Calendar Widget
          CartoonCard(
            margin: const EdgeInsets.symmetric(
              horizontal: AppSpace.lg,
              vertical: AppSpace.sm,
            ),
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: TableCalendar<CalendarEvent>(
                // 큰 글씨에서 요일이 잘리지 않게 글자 크기를 따라간다.
                daysOfWeekHeight:
                    MediaQuery.textScalerOf(context).scale(AppType.caption) *
                    1.8,
                firstDay: DateTime(2020, 1, 1),
                lastDay: DateTime(2030, 12, 31),
                focusedDay: _focusedDay,
                calendarFormat: _calendarFormat,
                availableCalendarFormats: const {
                  CalendarFormat.month: '월',
                  CalendarFormat.twoWeeks: '2주',
                  CalendarFormat.week: '주',
                },
                locale: 'ko_KR',
                selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                eventLoader: _getEventsForDay,
                startingDayOfWeek: StartingDayOfWeek.sunday,
                headerStyle: HeaderStyle(
                  formatButtonVisible: true,
                  // 누르면 바뀔 형식이 아니라 지금 보고 있는 형식을 적는다.
                  formatButtonShowsNext: false,
                  titleCentered: true,
                  titleTextStyle: TextStyle(
                    fontSize: AppType.body,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                  formatButtonTextStyle: TextStyle(
                    fontSize: AppType.caption,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                  formatButtonDecoration: BoxDecoration(
                    color: AppTheme.primarySoft,
                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                  ),
                ),
                calendarStyle: CalendarStyle(
                  todayDecoration: BoxDecoration(
                    color: AppTheme.primarySoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppTheme.primaryColor,
                      width: 1.5,
                    ),
                  ),
                  todayTextStyle: TextStyle(
                    color: AppTheme.ink,
                    fontWeight: FontWeight.bold,
                  ),
                  selectedDecoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    shape: BoxShape.circle,
                  ),
                  selectedTextStyle: TextStyle(
                    color: AppTheme.onPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                  markersMaxCount: 0, // 기본 마커 숨김 (커스텀 사용)
                  outsideDaysVisible: false,
                ),
                calendarBuilders: CalendarBuilders(
                  defaultBuilder: (context, day, focusedDay) {
                    if (!calendarState.isHoliday(day)) return null;
                    return Center(
                      child: Text(
                        '${day.day}',
                        style: TextStyle(
                          color: AppTheme.errorColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  },
                  todayBuilder: (context, day, focusedDay) {
                    if (!calendarState.isHoliday(day)) return null;
                    return Center(
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppTheme.primarySoft,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.primaryColor,
                            width: 1.5,
                          ),
                        ),
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        child: Text(
                          '${day.day}',
                          style: TextStyle(
                            color: AppTheme.errorColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    );
                  },
                  markerBuilder: (context, day, events) {
                    final dayKey =
                        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
                    final hasMission = missionCompletedDates.containsKey(
                      dayKey,
                    );

                    if (events.isEmpty && !hasMission) return null;

                    // 점 색은 누구의 것인지: 나 / 상대 / 함께, 그리고 공휴일.
                    final myId = ref.read(currentUserProvider)?.id;
                    final colors = <Color>{
                      for (final e in events) _ownerColor(e, myId),
                    };
                    final dots = <Widget>[
                      if (hasMission)
                        const Text(
                          '\u2764\uFE0F',
                          style: TextStyle(fontSize: 6),
                        ),
                      for (final color in colors) _buildDot(color),
                    ];

                    return Positioned(
                      bottom: 1,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: dots,
                      ),
                    );
                  },
                ),
                onDaySelected: (selectedDay, focusedDay) {
                  setState(() {
                    _selectedDay = selectedDay;
                    _focusedDay = focusedDay;
                  });
                  ref.read(calendarProvider.notifier).selectDay(selectedDay);
                },
                onFormatChanged: (format) {
                  setState(() => _calendarFormat = format);
                },
                onPageChanged: _onPageChanged,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xs),

          // 범례
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _buildLegend(AppTheme.primaryColor, '나'),
                _buildLegend(AppTheme.youColor, '상대'),
                _buildLegend(AppTheme.usColor, '함께'),
                _buildLegend(AppTheme.errorColor, '공휴일'),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '\u2764\uFE0F',
                      style: TextStyle(fontSize: AppType.caption),
                    ),
                    SizedBox(width: AppSpace.xs),
                    Text(
                      '미션',
                      style: TextStyle(
                        fontSize: AppType.caption,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (calendarState.deviceCalendarEnabled)
                  _buildLegend(AppTheme.mint, '기기'),
                if (calendarState.holidayOverlayEnabled)
                  _buildLegend(AppTheme.errorColor, '공휴일'),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xs),

          // Loading indicator
          if (calendarState.isLoading)
            const Shimmer(child: SkeletonBox(height: AppSpace.xxs)),
        ],
        day: [
          // Mood for selected day
          if (_selectedDay != null &&
              calendarState.getMoodsForDay(_selectedDay!).isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.page,
                vertical: AppSpace.xs,
              ),
              child: Row(
                children: calendarState
                    .getMoodsForDay(_selectedDay!)
                    .map(
                      (mood) => Padding(
                        padding: const EdgeInsets.only(right: AppSpace.lg),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MoodFace(moodKey: mood.emoji, size: 26),
                            const SizedBox(width: AppSpace.sm),
                            Text(
                              mood.nickname,
                              style: TextStyle(
                                fontSize: AppType.sub,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),

          // Events List
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                final yearMonth = DateFormat('yyyy-MM').format(_focusedDay);
                await ref
                    .read(calendarProvider.notifier)
                    .fetchEvents(yearMonth);
              },
              child: _buildEventsList(selectedEvents),
            ),
          ),
        ],
      ),
    );
  }

  /// 넓은 화면에서는 달력과 그날 일정을 나란히, 좁으면 위아래로 놓는다.
  Widget _arrange(
    bool twoPane, {
    required List<Widget> month,
    required List<Widget> day,
  }) {
    if (!twoPane) {
      return LayoutBuilder(
        builder: (context, constraints) {
          // 접은 폴더블처럼 낮은 화면에서는 달력 아래가 모자라므로 통째로 스크롤한다.
          if (constraints.maxHeight >= 580) {
            return Column(children: [...month, ...day]);
          }
          return SingleChildScrollView(
            child: Column(
              children: [
                ...month,
                SizedBox(height: 280, child: Column(children: day)),
              ],
            ),
          );
        },
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SingleChildScrollView(child: Column(children: month)),
        ),
        Expanded(child: Column(children: day)),
      ],
    );
  }

  Widget _buildEventsList(List<CalendarEvent> events) {
    if (events.isEmpty) {
      return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: constraints.maxHeight,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.event_note_outlined,
                    size: 48,
                    color: AppTheme.ink.withValues(alpha: 0.25),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    _selectedDay != null
                        ? '${DateFormat('M월 d일').format(_selectedDay!)}에 일정이 없습니다'
                        : '날짜를 선택하세요',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: AppType.sub,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      // 아래 여백은 + 버튼이 마지막 일정을 가리지 않게
      padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, 88),
      itemCount: events.length,
      itemBuilder: (context, index) {
        final event = events[index];
        final isAutoAnniversary = event.isAuto;

        Color iconBgColor;
        Color iconColor;
        IconData icon;

        if (event.eventType == 'holiday') {
          iconBgColor = AppTheme.primarySoft;
          iconColor = AppTheme.errorColor;
          icon = Icons.flag;
        } else if (event.eventType == 'device') {
          iconBgColor = AppTheme.mintSoft;
          iconColor = AppTheme.mint;
          icon = Icons.event_note;
        } else if (event.eventType == 'feed') {
          iconBgColor = AppTheme.peachSoft;
          iconColor = AppTheme.peach;
          icon = Icons.photo_library;
        } else if (isAutoAnniversary) {
          iconBgColor = AppTheme.primarySoft;
          iconColor = AppTheme.primaryColor;
          icon = event.title.contains('생일') ? Icons.cake : Icons.celebration;
        } else if (event.isAnniversary) {
          iconBgColor = AppTheme.primaryLight.withValues(alpha: 0.2);
          iconColor = AppTheme.primaryColor;
          icon = Icons.favorite;
        } else {
          iconBgColor = AppTheme.skySoft;
          iconColor = AppTheme.sky;
          icon = Icons.event;
        }

        // 사용자가 만든 일정만 탭/삭제 가능
        final isUserEvent =
            !event.isAuto &&
            event.eventType != 'feed' &&
            event.eventType != 'device' &&
            event.eventType != 'holiday';

        return CartoonCard(
          child: ListTile(
            onTap: () => _showEventDetail(event),
            onLongPress: isUserEvent ? () => _showDeleteConfirm(event) : null,
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBgColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            title: Row(
              children: [
                Flexible(
                  child: Text(
                    event.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: AppType.sub,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isAutoAnniversary) ...[
                  const SizedBox(width: AppSpace.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.xs,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primarySoft,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '자동',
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
            subtitle: event.description != null
                ? Text(
                    event.description!,
                    style: const TextStyle(fontSize: AppType.caption),
                  )
                : null,
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  DateFormat('M/d').format(event.date),
                  style: TextStyle(
                    fontSize: AppType.caption,
                    color: AppTheme.textSecondary,
                  ),
                ),
                if (event.repeatType != null && event.repeatType != 'NONE')
                  Text(
                    event.repeatType == 'YEARLY' ? '매년' : '매월',
                    style: TextStyle(
                      fontSize: AppType.caption,
                      color: AppTheme.textHint,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
