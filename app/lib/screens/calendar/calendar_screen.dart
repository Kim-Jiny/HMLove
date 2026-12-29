import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../widgets/cute/mood_face.dart';
import '../../core/theme.dart';
import '../../core/top_snackbar.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/mission_provider.dart';
import 'widgets/add_option_tile.dart';
import 'widgets/device_calendar_settings_sheet.dart';
import '../../widgets/soft_ui.dart';
import '../../widgets/common/confirm_dialog.dart';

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
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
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

  Future<void> _showAddEventSheet() async {
    if (mounted) {
      setState(() => _suppressBackgroundResize = true);
    }
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.ink.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              '추가하기',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            AddOptionTile(
              icon: Icons.event,
              title: '일정 추가',
              subtitle: '기념일이나 약속을 추가하세요',
              color: AppTheme.primaryColor,
              onTap: () => Navigator.pop(context, 'event'),
            ),
            const SizedBox(height: 12),
            AddOptionTile(
              icon: Icons.mail_outline,
              title: '편지 쓰기',
              subtitle: '사랑하는 사람에게 편지를 보내세요',
              color: AppTheme.peach,
              onTap: () => Navigator.pop(context, 'letter'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );

    if (mounted) {
      setState(() => _suppressBackgroundResize = false);
    }

    if (!mounted || action == null) return;

    switch (action) {
      case 'event':
        await _showCreateEventDialog();
        break;
      case 'letter':
        final selectedDate = _selectedDay ?? DateTime.now();
        final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
        context.push('/letter/write?date=$dateStr');
        break;
    }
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
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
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
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    event.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (event.isAuto)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      '자동',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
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
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _showEditEventDialog(event);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('수정'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _showDeleteConfirm(event);
                      },
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: Colors.red,
                      ),
                      label: const Text(
                        '삭제',
                        style: TextStyle(color: Colors.red),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red),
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
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.textSecondary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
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
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
                      const SizedBox(height: 12),
                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: '설명 (선택)',
                          hintText: '일정에 대한 설명을 입력하세요',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Text('날짜: '),
                          Text(
                            DateFormat('yyyy년 M월 d일').format(event.date),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        value: isAnniversary,
                        onChanged: (v) =>
                            setDialogState(() => isAnniversary = v ?? false),
                        title: const Text(
                          '기념일로 표시',
                          style: TextStyle(fontSize: 14),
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
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('취소'),
                  ),
                  FilledButton(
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
                                      descriptionController.text.trim().isEmpty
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
                                final error = ref.read(calendarProvider).error;
                                showTopSnackBar(
                                  outerContext,
                                  error ?? '일정 수정에 실패했습니다',
                                  isError: true,
                                );
                              }
                            }
                          },
                    child: isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('수정'),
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
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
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
                      const SizedBox(height: 20),
                      const Text(
                        '새 일정',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: titleController,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: '제목',
                          hintText: '일정 제목을 입력하세요',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: '설명 (선택)',
                          hintText: '일정에 대한 설명을 입력하세요',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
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
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        value: isAnniversary,
                        onChanged: (v) =>
                            setDialogState(() => isAnniversary = v ?? false),
                        title: const Text(
                          '기념일로 표시',
                          style: TextStyle(fontSize: 14),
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
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48,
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
                          const SizedBox(width: 12),
                          Expanded(
                            child: SizedBox(
                              height: 48,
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
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text('추가'),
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

    return Scaffold(
      resizeToAvoidBottomInset: !_suppressBackgroundResize,
      appBar: AppBar(
        title: const Text('캘린더'),
        actions: [
          IconButton(
            icon: Icon(
              Icons.edit_calendar_outlined,
              color: calendarState.deviceCalendarEnabled
                  ? AppTheme.primaryColor
                  : null,
            ),
            tooltip: '기기 캘린더 연동',
            onPressed: _showDeviceCalendarSettings,
          ),
        ],
      ),
      body: Column(
        children: [
          // Calendar Widget
          CartoonCard(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TableCalendar<CalendarEvent>(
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
                  titleTextStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                  formatButtonTextStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                  formatButtonDecoration: BoxDecoration(
                    color: AppTheme.primarySoft,
                    border: Border.all(
                      color: AppTheme.ink,
                      width: AppTheme.outlineWidth,
                    ),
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
                  todayTextStyle: const TextStyle(
                    color: AppTheme.ink,
                    fontWeight: FontWeight.bold,
                  ),
                  selectedDecoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppTheme.ink,
                      width: AppTheme.outlineWidth,
                    ),
                  ),
                  selectedTextStyle: const TextStyle(
                    color: Colors.white,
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
                        style: const TextStyle(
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
                          style: const TextStyle(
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

                    final types = <String>{};
                    for (final e in events) {
                      types.add(e.eventType);
                    }
                    final dots = <Widget>[];
                    if (hasMission) {
                      dots.add(
                        const Text(
                          '\u2764\uFE0F',
                          style: TextStyle(fontSize: 6),
                        ),
                      );
                    }
                    if (types.contains('anniversary')) {
                      dots.add(_buildDot(AppTheme.primaryColor));
                    }
                    if (types.contains('schedule')) {
                      dots.add(_buildDot(AppTheme.sky));
                    }
                    if (types.contains('feed')) {
                      dots.add(_buildDot(AppTheme.peach));
                    }
                    if (types.contains('device')) {
                      dots.add(_buildDot(AppTheme.mint));
                    }
                    if (types.contains('holiday')) {
                      dots.add(_buildDot(AppTheme.errorColor));
                    }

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
          const SizedBox(height: 4),

          // 범례
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _buildLegend(AppTheme.primaryColor, '기념일'),
                _buildLegend(AppTheme.sky, '일정'),
                _buildLegend(AppTheme.peach, '피드'),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Text('\u2764\uFE0F', style: TextStyle(fontSize: 8)),
                    SizedBox(width: 4),
                    Text(
                      '미션',
                      style: TextStyle(
                        fontSize: 11,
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
          const SizedBox(height: 4),

          // Loading indicator
          if (calendarState.isLoading)
            const LinearProgressIndicator(
              color: AppTheme.primaryColor,
              backgroundColor: Colors.transparent,
            ),

          // Mood for selected day
          if (_selectedDay != null &&
              calendarState.getMoodsForDay(_selectedDay!).isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: calendarState
                    .getMoodsForDay(_selectedDay!)
                    .map(
                      (mood) => Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MoodFace(moodKey: mood.emoji, size: 26),
                            const SizedBox(width: 6),
                            Text(
                              mood.nickname,
                              style: const TextStyle(
                                fontSize: 14,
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
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddEventSheet,
        child: const Icon(Icons.add),
      ),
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
                  const SizedBox(height: 12),
                  Text(
                    _selectedDay != null
                        ? '${DateFormat('M월 d일').format(_selectedDay!)}에 일정이 없습니다'
                        : '날짜를 선택하세요',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 14,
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
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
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
                      fontSize: 14,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isAutoAnniversary) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primarySoft,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      '자동',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            subtitle: event.description != null
                ? Text(event.description!, style: const TextStyle(fontSize: 12))
                : null,
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  DateFormat('M/d').format(event.date),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
                if (event.repeatType != null && event.repeatType != 'NONE')
                  Text(
                    event.repeatType == 'YEARLY' ? '매년' : '매월',
                    style: const TextStyle(
                      fontSize: 11,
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
