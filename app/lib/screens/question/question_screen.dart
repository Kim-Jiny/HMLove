import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/top_snackbar.dart';
import '../../models/daily_question.dart';
import '../../providers/auth_provider.dart';
import '../../providers/couple_provider.dart';
import '../../providers/question_provider.dart';
import '../../widgets/soft_ui.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';

class QuestionScreen extends ConsumerStatefulWidget {
  const QuestionScreen({super.key});

  @override
  ConsumerState<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends ConsumerState<QuestionScreen> {
  final _answerController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(questionProvider.notifier).fetchToday();
      ref.read(questionProvider.notifier).fetchHistory(refresh: true);
    });
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _submitAnswer() async {
    final answer = _answerController.text.trim();
    if (answer.isEmpty) return;
    setState(() => _isSubmitting = true);
    final success = await ref
        .read(questionProvider.notifier)
        .submitAnswer(answer);
    if (mounted) {
      setState(() => _isSubmitting = false);
      if (success) {
        _answerController.clear();
        showTopSnackBar(context, '답변이 제출되었습니다!');
      } else {
        showTopSnackBar(context, '답변 제출에 실패했습니다.', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(questionProvider);
    final userId = ref.watch(currentUserProvider)?.id;
    final coupleState = ref.watch(coupleProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('오늘의 질문')),
      body: RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: () async {
          await Future.wait([
            ref.read(questionProvider.notifier).fetchToday(),
            ref.read(questionProvider.notifier).fetchHistory(refresh: true),
          ]);
        },
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.page),
          children: [
            // 오늘의 질문 카드
            if (state.isLoading && state.today == null)
              Skeleton.article(scroll: false, inset: false)
            else if (state.today != null)
              _TodayQuestionCard(
                question: state.today!,
                userId: userId ?? '',
                partnerName:
                    coupleState.couple?.partnerDisplayName(userId ?? '') ??
                    '상대방',
                answerController: _answerController,
                isSubmitting: _isSubmitting,
                onSubmit: _submitAnswer,
              ),

            const SizedBox(height: AppSpace.xxl),

            // 히스토리
            const Text(
              '지난 질문',
              style: TextStyle(
                fontSize: AppType.body,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpace.md),
            if (state.history.isEmpty && !state.isHistoryLoading)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.xxl),
                  child: Text(
                    '아직 지난 질문이 없어요',
                    style: TextStyle(
                      fontSize: AppType.sub,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),
            ...state.history.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: _HistoryCard(
                  item: item,
                  userId: userId ?? '',
                  partnerName:
                      coupleState.couple?.partnerDisplayName(userId ?? '') ??
                      '상대방',
                ),
              ),
            ),
            if (state.hasMore)
              Center(
                child: state.isHistoryLoading
                    ? Skeleton.cards(count: 1, scroll: false, inset: false)
                    : PressScale(
                        child: TextButton(
                          onPressed: () => ref
                              .read(questionProvider.notifier)
                              .fetchHistory(),
                          child: const Text('더 보기'),
                        ),
                      ),
              ),
            const SizedBox(height: AppSpace.xxl),
          ],
        ),
      ),
    );
  }
}

class _TodayQuestionCard extends StatelessWidget {
  final DailyQuestion question;
  final String userId;
  final String partnerName;
  final TextEditingController answerController;
  final bool isSubmitting;
  final VoidCallback onSubmit;

  const _TodayQuestionCard({
    required this.question,
    required this.userId,
    required this.partnerName,
    required this.answerController,
    required this.isSubmitting,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final mine = question.myAnswer;
    final theirs = question.partnerAnswer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          question.date,
          style: TextStyle(
            fontSize: AppType.caption,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(
          question.questionText,
          style: TextStyle(
            fontSize: AppType.heading,
            fontWeight: FontWeight.w700,
            height: 1.4,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpace.xxl),

        // 상대 답변: 상대 색
        if (theirs != null)
          _AnswerBubble(
            label: '$partnerName의 답',
            answer: theirs.answer,
            color: AppTheme.youSoft,
          )
        else if (question.partnerAnswered)
          _AnswerBubble(
            label: partnerName,
            answer: '답을 쓰면 볼 수 있어요',
            color: AppTheme.youSoft,
          ),
        const SizedBox(height: AppSpace.md),

        // 내 답변: 내 색
        if (mine != null) ...[
          _AnswerBubble(
            label: '나의 답',
            answer: mine.answer,
            color: AppTheme.primarySoft,
          ),
          if (theirs == null && !question.partnerAnswered) ...[
            const SizedBox(height: AppSpace.md),
            Text(
              '$partnerName의 답을 기다리고 있어요',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppType.sub,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ] else ...[
          TextField(
            controller: answerController,
            maxLength: 500,
            minLines: 4,
            maxLines: 8,
            decoration: InputDecoration(
              hintText: '내 답',
              fillColor: AppTheme.primarySoft,
              counterText: '',
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          PressScale(
            child: FilledButton(
              onPressed: isSubmitting ? null : onSubmit,
              child: isSubmitting
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.onPrimary,
                      ),
                    )
                  : const Text('답 남기기'),
            ),
          ),
        ],
      ],
    );
  }
}

class _AnswerBubble extends StatelessWidget {
  final String label;
  final String answer;
  final Color color;

  const _AnswerBubble({
    required this.label,
    required this.answer,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: AppType.caption,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            answer,
            style: TextStyle(
              fontSize: AppType.sub,
              height: 1.5,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final QuestionHistoryItem item;
  final String userId;
  final String partnerName;

  const _HistoryCard({
    required this.item,
    required this.userId,
    required this.partnerName,
  });

  @override
  Widget build(BuildContext context) {
    return CartoonCard(
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.xs,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          0,
          AppSpace.lg,
          AppSpace.lg,
        ),
        title: Text(
          item.questionText,
          style: const TextStyle(
            fontSize: AppType.sub,
            fontWeight: FontWeight.w500,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          item.date,
          style: TextStyle(fontSize: AppType.caption, color: AppTheme.textHint),
        ),
        trailing: Icon(
          item.bothAnswered ? Icons.check_circle : Icons.radio_button_unchecked,
          color: item.bothAnswered ? AppTheme.primaryColor : AppTheme.textHint,
          size: 20,
        ),
        children: [
          if (item.myAnswer != null)
            _AnswerBubble(
              label: '나의 답변',
              answer: item.myAnswer!.answer,
              color: AppTheme.primaryColor,
            ),
          if (item.myAnswer != null && item.partnerAnswer != null)
            const SizedBox(height: AppSpace.sm),
          if (item.partnerAnswer != null)
            _AnswerBubble(
              label: '$partnerName의 답변',
              answer: item.partnerAnswer!.answer,
              color: AppTheme.youColor,
            )
          else if (item.partnerAnswered)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: Text(
                '$partnerName이(가) 답변했어요 (아직 미공개)',
                style: TextStyle(
                  fontSize: AppType.sub,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          if (item.myAnswer == null &&
              item.partnerAnswer == null &&
              !item.partnerAnswered)
            Text(
              '답변 없음',
              style: TextStyle(fontSize: AppType.sub, color: AppTheme.textHint),
            ),
        ],
      ),
    );
  }
}
