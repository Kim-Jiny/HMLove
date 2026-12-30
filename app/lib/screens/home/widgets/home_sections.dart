import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/mood_emojis.dart';
import '../../../core/theme.dart';
import '../../../models/daily_question.dart';
import '../../../widgets/common/sheet_row.dart';
import '../../../widgets/cute/mood_face.dart';
import '../../../widgets/cute/motion.dart';
import '../../../core/design_tokens.dart';

/// 겹친 두 원: 왼쪽이 나, 오른쪽이 상대. 원 안에 오늘 기분.
class PairOrbs extends StatelessWidget {
  final String myName;
  final String partnerName;
  final String? myMood;
  final String? partnerMood;
  final VoidCallback onPickMood;

  const PairOrbs({
    super.key,
    required this.myName,
    required this.partnerName,
    required this.myMood,
    required this.partnerMood,
    required this.onPickMood,
  });

  static const _size = 160.0;
  static const _overlap = 22.0;

  Widget _orb(String name, String? mood, Color soft, {required bool mine}) {
    final moodText = mood == null
        ? (mine ? '기분 남기기' : '아직이에요')
        : (moodLabels[mood] ?? '');
    return Semantics(
      label: '$name, $moodText',
      excludeSemantics: true,
      button: mine,
      onTap: mine ? onPickMood : null,
      child: Bouncy(
        onTap: mine ? onPickMood : null,
        child: Container(
          width: _size,
          height: _size,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
          decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                MoodFace(moodKey: mood, size: 64, pop: true),
                const SizedBox(height: AppSpace.sm),
                Text(
                  name,
                  style: TextStyle(
                    fontSize: AppType.sub,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  moodText,
                  style: TextStyle(
                    fontSize: AppType.caption,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: _size * 2 - _overlap,
          height: _size,
          child: Stack(
            children: [
              _orb(myName, myMood, AppTheme.primarySoft, mine: true),
              Positioned(
                left: _size - _overlap,
                child: _orb(
                  partnerName,
                  partnerMood,
                  AppTheme.youSoft.withValues(alpha: 0.85),
                  mine: false,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 함께한 날수와 다음 기념일. 날짜를 누르면 수정, 기념일 줄을 누르면 목록.
class DaysTogether extends StatelessWidget {
  final int? days;
  final DateTime? startDate;
  final String? nextName;
  final int? nextDaysLeft;
  final VoidCallback onEditDate;
  final VoidCallback onAnniversary;

  const DaysTogether({
    super.key,
    required this.days,
    required this.startDate,
    required this.nextName,
    required this.nextDaysLeft,
    required this.onEditDate,
    required this.onAnniversary,
  });

  @override
  Widget build(BuildContext context) {
    final sub = TextStyle(fontSize: AppType.sub, color: AppTheme.textSecondary);
    final start = startDate;
    return Column(
      children: [
        const SizedBox(height: AppSpace.md),
        Semantics(
          button: true,
          hint: '사귄 날짜 수정',
          child: InkWell(
            onTap: onEditDate,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Column(
                children: [
                  Text(
                    days == null ? '사귄 날을 알려주세요' : '$days일',
                    style: TextStyle(
                      fontSize: days == null ? 20 : 44,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: days == null ? 0 : -1.5,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  if (start != null)
                    Text(
                      '${DateFormat('yyyy.MM.dd').format(start)}부터',
                      style: sub,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (nextName != null)
          PressScale(
            child: TextButton(
              onPressed: onAnniversary,
              child: Text(
                '$nextName까지 $nextDaysLeft일 남았어요',
                style: TextStyle(color: AppTheme.usColor),
              ),
            ),
          ),
      ],
    );
  }
}

/// 콕 보내기. 상대 연결 전에는 초대 버튼으로 바뀐다.
class PokeButtons extends StatelessWidget {
  final bool waitingForPartner;
  final VoidCallback onInvite;
  final VoidCallback onMiss;
  final VoidCallback onOther;

  const PokeButtons({
    super.key,
    required this.waitingForPartner,
    required this.onInvite,
    required this.onMiss,
    required this.onOther,
  });

  @override
  Widget build(BuildContext context) {
    final filled = FilledButton.styleFrom(
      backgroundColor: AppTheme.youColor,
      foregroundColor: AppTheme.onPrimary,
      shape: const StadiumBorder(),
    );
    final plain = FilledButton.styleFrom(
      backgroundColor: AppTheme.cardColor,
      foregroundColor: AppTheme.textPrimary,
      shape: const StadiumBorder(),
    );
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpace.sm,
        left: AppSpace.xl,
        right: AppSpace.xl,
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: waitingForPartner
            ? [
                PressScale(
                  child: FilledButton(
                    style: filled,
                    onPressed: onInvite,
                    child: const Text('상대 초대하기'),
                  ),
                ),
              ]
            : [
                PressScale(
                  child: FilledButton(
                    style: filled,
                    onPressed: onMiss,
                    child: const Text('보고 싶어 보내기'),
                  ),
                ),
                PressScale(
                  child: FilledButton(
                    style: plain,
                    onPressed: onOther,
                    child: const Text('다른 콕'),
                  ),
                ),
              ],
      ),
    );
  }
}

/// 오늘의 질문 한 줄. 내 답 여부에 따라 행동 이름이 바뀐다.
class QuestionRow extends StatelessWidget {
  final DailyQuestion question;
  final String partnerName;
  final bool waitingForPartner;
  final VoidCallback onTap;

  const QuestionRow({
    super.key,
    required this.question,
    required this.partnerName,
    required this.waitingForPartner,
    required this.onTap,
  });

  ({String status, String action}) get _state {
    final q = question;
    final revealed = q.canReveal && q.partnerAnswer != null;
    if (q.myAnswer == null) {
      final answered = q.partnerAnswered || q.partnerAnswer != null;
      return (
        status: answered ? '$partnerName님은 답했어요' : '아직 답하지 않았어요',
        action: '답하기',
      );
    }
    if (revealed) return (status: '둘 다 답했어요', action: '보기');
    return (
      status: waitingForPartner ? '답변을 남겼어요' : '상대의 답을 기다려요',
      action: '확인',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return SheetRow(
      icon: Icons.question_mark_rounded,
      color: AppTheme.usColor,
      background: AppTheme.usSoft,
      title: question.questionText,
      subtitle: state.status,
      action: state.action,
      onTap: onTap,
    );
  }
}
