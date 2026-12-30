import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../widgets/common/content_frame.dart';
import '../../core/constants.dart';
import '../../core/next_anniversary.dart';
import '../../widgets/common/sheet_row.dart';
import '../../core/mood_emojis.dart';
import '../../widgets/cute/mood_face.dart';
import '../../widgets/cute/motion.dart';
import '../../core/theme.dart';
import '../../core/top_snackbar.dart';
import '../../core/widget_service.dart';
import '../../widgets/banner_ad_widget.dart';
import '../couple/invite_code_dialog.dart';
import 'widgets/home_sections.dart';
import '../../providers/auth_provider.dart';
import '../../providers/couple_provider.dart';
import '../../providers/mood_provider.dart';
import '../../providers/letter_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/mission_provider.dart';
import '../../providers/question_provider.dart';
import '../../providers/doodle_provider.dart';
import '../../providers/home_summary_provider.dart';
import '../../providers/poke_provider.dart';
import '../../models/poke.dart';
import '../../widgets/poke/poke_picker_sheet.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../core/design_tokens.dart';
import '../../widgets/common/skeleton.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Fetch data on load

    Future.microtask(() async {
      if (!mounted) return;
      await fetchAndApplyHomeSummary(ref);
      if (!mounted) return;
      _syncWidgetCouple(ref.read(coupleProvider));
      _syncWidgetMood(ref.read(moodProvider));
      _syncWidgetDoodle(ref.read(doodleProvider));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // App going to background → sync all widget data
      _syncWidgetCouple(ref.read(coupleProvider));
      _syncWidgetMood(ref.read(moodProvider));
      _syncWidgetDoodle(ref.read(doodleProvider));
    } else if (state == AppLifecycleState.resumed) {
      // App returning to foreground → refresh all data
      fetchAndApplyHomeSummary(ref);
    }
  }

  void _syncWidgetCouple(dynamic coupleState) {
    final couple = coupleState.couple;
    // 아직 못 불러온 것일 수 있다(로딩·오프라인). 해제와 로그아웃은 각자 비운다.
    if (couple == null) return;
    final u = ref.read(currentUserProvider);
    final anniversary = nextAnniversary(couple.startDate);
    WidgetService.updateCoupleData(
      myName: u?.nickname ?? '나',
      partnerName: couple.partnerDisplayName(u?.id ?? ''),
      daysTogether: couple.daysTogether,
      startDate:
          '${couple.startDate.year}.${couple.startDate.month.toString().padLeft(2, '0')}.${couple.startDate.day.toString().padLeft(2, '0')}',
      nextAnniversaryName: anniversary?['name'] as String?,
      nextAnniversaryDaysLeft: anniversary?['daysLeft'] as int?,
    );
  }

  void _syncWidgetMood(dynamic moodState) {
    WidgetService.updateMoodData(
      myMoodKey: moodState.myMood?.emoji,
      partnerMoodKey: moodState.partnerMood?.emoji,
    );
  }

  void _syncWidgetDoodle(DoodleState doodleState) {
    final latest = doodleState.latestReceived;
    WidgetService.updateDoodleData(
      imageUrl: latest?.imageUrl,
      receivedAt: latest?.createdAt,
      senderName: latest?.senderNickname,
    );
  }

  /// 넓은 화면에서는 두 묶음을 나란히, 좁으면 위아래로 놓는다.
  List<Widget> _arrange(
    bool twoPane, {
    required List<Widget> us,
    required List<Widget> waiting,
  }) {
    if (!twoPane) return [...us, ...waiting];
    Widget column(List<Widget> children) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [column(us), column(waiting)],
      ),
    ];
  }

  Future<void> _sendPoke(PokeKind kind) async {
    final result = await ref.read(pokeProvider.notifier).send(kind);
    if (!mounted) return;
    showTopSnackBar(
      context,
      result.ok ? '${kind.label} 콕을 보냈어요' : result.error!,
      isError: !result.ok,
    );
  }

  Future<void> _pickPoke() async {
    final kind = await showPokePickerSheet(context);
    if (kind != null) _sendPoke(kind);
  }

  void _showEditStartDate(DateTime? currentDate) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: currentDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: '사귄 날짜를 선택하세요',
      cancelText: '취소',
      confirmText: '변경',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(
              context,
            ).colorScheme.copyWith(primary: AppTheme.primaryColor),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      final confirm = await showConfirmDialog(
        context,
        title: '사귄 날짜 변경',
        message: '${DateFormat('yyyy년 M월 d일').format(picked)}로 변경할까요?',
        confirmLabel: '변경',
      );

      if (confirm == true && mounted) {
        final success = await ref
            .read(coupleProvider.notifier)
            .updateStartDate(picked);
        if (mounted) {
          showTopSnackBar(
            context,
            success ? '사귄 날짜가 변경되었습니다.' : '날짜 변경에 실패했습니다.',
            isError: !success,
          );
        }
      }
    }
  }

  void _showMoodPicker() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          '오늘의 기분을 골라주세요',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Wrap(
            spacing: 10,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              for (final entry in moodLabels.entries.indexed)
                FadeSlideIn(
                  index: entry.$1 ~/ 3,
                  child: Bouncy(
                    pressedScale: 0.85,
                    onTap: () async {
                      Navigator.pop(context);
                      await ref
                          .read(moodProvider.notifier)
                          .setMood(emoji: entry.$2.key);
                    },
                    child: SizedBox(
                      width: 72,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          MoodFace(moodKey: entry.$2.key, size: 54),
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            entry.$2.value,
                            style: const TextStyle(
                              fontSize: AppType.caption,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final isSolo = ref.watch(isSoloProvider);
    final coupleState = ref.watch(coupleProvider);
    final daysTogether = ref.watch(daysSinceStartProvider);
    final moodState = ref.watch(moodProvider);
    final unreadLetters = ref.watch(unreadLettersCountProvider);
    final unreadNotifications = ref.watch(unreadNotificationCountProvider);
    final missionState = ref.watch(missionProvider);
    final questionState = ref.watch(questionProvider);

    // Sync widget data when couple/mood/doodle changes
    ref.listen(coupleProvider, (_, next) => _syncWidgetCouple(next));
    ref.listen(moodProvider, (_, next) => _syncWidgetMood(next));
    ref.listen(doodleProvider, (_, next) => _syncWidgetDoodle(next));

    final couple = coupleState.couple;
    final anniversary = nextAnniversary(couple?.startDate);

    Future<void> onCompleteMission(String id) async {
      final success = await ref
          .read(missionProvider.notifier)
          .completeMission(id);
      if (!context.mounted) return;
      showTopSnackBar(
        context,
        success ? '미션 완료!' : '미션 완료에 실패했습니다.',
        isError: !success,
      );
    }

    Future<void> onCancelMission(String id) async {
      final confirm = await showConfirmDialog(
        context,
        title: '미션 취소',
        message: '미션 완료를 취소할까요?',
        confirmLabel: '취소하기',
        cancelLabel: '아니오',
        destructive: true,
      );
      if (confirm != true) return;
      final success = await ref
          .read(missionProvider.notifier)
          .cancelMission(id);
      if (!context.mounted) return;
      showTopSnackBar(
        context,
        success ? '미션 완료가 취소되었습니다.' : '취소에 실패했습니다.',
        isError: !success,
      );
    }

    final myId = user?.id ?? '';
    final partnerName = couple?.partnerDisplayName(myId) ?? '상대방';
    final waiting = isSolo && couple != null;
    final question = questionState.today;
    final missions = [
      (missionState.daily, '오늘 미션'),
      (missionState.weekly, '이번 주 미션'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('오늘'),
        actions: [
          PressScale(
            child: IconButton(
              tooltip: '알림',
              icon: Badge(
                isLabelVisible: unreadNotifications > 0,
                label: Text('$unreadNotifications'),
                backgroundColor: AppTheme.youColor,
                child: const Icon(Icons.notifications_none_rounded),
              ),
              onPressed: () => context.push('/notifications'),
            ),
          ),
          PressScale(
            child: IconButton(
              tooltip: '우리 (설정)',
              icon: MoodFace(moodKey: moodState.myMood?.emoji, size: 32),
              onPressed: () => context.push('/more'),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: () => fetchAndApplyHomeSummary(ref),
        child: coupleState.isLoading && couple == null
            ? Skeleton.today()
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(
                  top: AppSpace.sm,
                  bottom: AppSpace.xxl,
                ),
                children: _arrange(
                  WideLayout.isTwoPane(context),
                  us: [
                    PairOrbs(
                      myName: user?.nickname ?? '나',
                      partnerName: partnerName,
                      myMood: moodState.myMood?.emoji,
                      partnerMood: moodState.partnerMood?.emoji,
                      onPickMood: _showMoodPicker,
                    ),
                    DaysTogether(
                      days: daysTogether,
                      startDate: couple?.startDate,
                      nextName: anniversary?['name'] as String?,
                      nextDaysLeft: anniversary?['daysLeft'] as int?,
                      onEditDate: () => _showEditStartDate(couple?.startDate),
                      onAnniversary: () => context.push('/anniversary'),
                    ),
                    PokeButtons(
                      waitingForPartner: waiting,
                      onInvite: () {
                        if (couple != null) {
                          showInviteCodeDialog(context, couple.inviteCode);
                        }
                      },
                      onMiss: () => _sendPoke(PokeKind.miss),
                      onOther: _pickPoke,
                    ),
                  ],
                  waiting: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.xl,
                        AppSpace.xxl,
                        AppSpace.xl,
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '나를 기다리는 것',
                            style: TextStyle(
                              fontSize: AppType.sub,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          if (question != null)
                            QuestionRow(
                              question: question,
                              partnerName: partnerName,
                              waitingForPartner: isSolo,
                              onTap: () => context.push('/question'),
                            ),
                          if (unreadLetters > 0)
                            SheetRow(
                              icon: Icons.mail_outline,
                              color: AppTheme.youColor,
                              background: AppTheme.youSoft,
                              title: '$partnerName의 편지가 도착했어요',
                              subtitle: '읽지 않은 편지 $unreadLetters통',
                              action: '열기',
                              onTap: () => context.push('/letter'),
                            ),
                          if (question == null &&
                              unreadLetters == 0 &&
                              missionState.daily == null &&
                              missionState.weekly == null)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpace.lg,
                              ),
                              child: Text(
                                missionState.isLoading
                                    ? '불러오는 중이에요'
                                    : '지금은 기다리는 게 없어요',
                                style: TextStyle(
                                  fontSize: AppType.sub,
                                  color: AppTheme.textHint,
                                ),
                              ),
                            ),
                          for (final (mission, label) in missions)
                            if (mission != null)
                              SheetRow(
                                icon: mission.isCompleted
                                    ? Icons.check_circle
                                    : Icons.check,
                                color: mission.isCompleted
                                    ? AppTheme.primaryColor
                                    : null,
                                title: mission.title,
                                subtitle: label,
                                action: mission.isCompleted ? '취소' : '완료',
                                onTap: () => mission.isCompleted
                                    ? onCancelMission(mission.id)
                                    : onCompleteMission(mission.id),
                              ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.xl),
                    BannerAdWidget(adUnitId: AppConstants.adMobHomeBanner),
                  ],
                ),
              ),
      ),
    );
  }
}
