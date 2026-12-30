import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../providers/letter_provider.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';

class LetterReadScreen extends ConsumerStatefulWidget {
  final String letterId;

  const LetterReadScreen({super.key, required this.letterId});

  @override
  ConsumerState<LetterReadScreen> createState() => _LetterReadScreenState();
}

class _LetterReadScreenState extends ConsumerState<LetterReadScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  bool _readRequested = false;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );

    Future.microtask(() {
      ref.read(letterProvider.notifier).fetchLetter(widget.letterId);
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final letterState = ref.watch(letterProvider);
    final letter = letterState.selectedLetter;

    // selectedLetter 가 아직 이 화면의 편지가 아니면(이전 선택 잔존 포함) 로딩 처리.
    if (letterState.isLoading ||
        letter == null ||
        letter.id != widget.letterId) {
      return Scaffold(
        appBar: AppBar(title: const Text('편지')),
        body: Skeleton.article(),
      );
    }

    final currentUserId = ApiClient.getUserId();
    final isWriter = letter.writerId == currentUserId;

    // 수신자이고 아직 배달 전이면 잠금 화면
    if (!isWriter && !letter.isDelivered) {
      return _buildLockedView(letter.deliveryDate);
    }

    // 수신자이고 배달 완료되었으면 읽음 처리 (한 번만)
    if (!isWriter && !letter.isRead && !_readRequested) {
      _readRequested = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(letterProvider.notifier).markAsRead(widget.letterId);
        }
      });
    }

    // Start fade animation
    if (!_fadeController.isCompleted && !_fadeController.isAnimating) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fadeController.forward();
      });
    }

    return _buildLetterView(letter, isWriter: isWriter);
  }

  Widget _buildLockedView(DateTime deliveryDate) {
    final now = DateTime.now();
    final difference = deliveryDate.difference(now);
    final days = difference.inDays;
    final hours = difference.inHours % 24;
    final minutes = difference.inMinutes % 60;

    return Scaffold(
      appBar: AppBar(title: const Text('편지')),
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppTheme.backgroundColor, AppTheme.backgroundColor],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Sealed envelope icon
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppTheme.primaryLight.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.mail_outlined,
                size: 50,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: AppSpace.xxl),
            Text(
              '아직 열어볼 수 없어요',
              style: TextStyle(
                fontSize: AppType.heading,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Text(
              '${DateFormat('yyyy년 M월 d일 HH:mm').format(deliveryDate.toLocal())}에 전달 예정',
              style: TextStyle(
                fontSize: AppType.sub,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpace.xxl),

            // Countdown
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 40),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.xxl,
                vertical: AppSpace.xl,
              ),
              decoration: BoxDecoration(
                color: AppTheme.cardColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _CountdownUnit(value: days.toString(), label: '일'),
                  Container(width: 1, height: 40, color: AppTheme.borderColor),
                  _CountdownUnit(
                    value: hours.toString().padLeft(2, '0'),
                    label: '시간',
                  ),
                  Container(width: 1, height: 40, color: AppTheme.borderColor),
                  _CountdownUnit(
                    value: minutes.toString().padLeft(2, '0'),
                    label: '분',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xxl),
            Text(
              '조금만 더 기다려주세요',
              style: TextStyle(
                fontSize: AppType.sub,
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLetterView(Letter letter, {required bool isWriter}) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('편지'),
        actions: [
          if (isWriter && !letter.isDelivered) ...[
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.xs),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.md,
                  vertical: AppSpace.xs,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.warningColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule_send_outlined,
                      size: 14,
                      color: AppTheme.warningColor,
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Text(
                      '${DateFormat('M/d HH:mm').format(letter.deliveryDate.toLocal())} 발송 예정',
                      style: TextStyle(
                        fontSize: AppType.caption,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.warningColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            PressScale(
              child: IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: '수정',
                onPressed: () {
                  context.push('/letter/write', extra: letter);
                },
              ),
            ),
          ],
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppTheme.backgroundColor, AppTheme.backgroundColor],
          ),
        ),
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.page),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpace.xxl),
              decoration: BoxDecoration(
                // 종이 색은 쓴 사람의 색.
                color: isWriter ? AppTheme.primarySoft : AppTheme.youSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // From
                  if (letter.writerNickname != null) ...[
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppTheme.cardColor,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              letter.writerNickname!.isNotEmpty
                                  ? letter.writerNickname![0]
                                  : '?',
                              style: TextStyle(
                                fontSize: AppType.body,
                                fontWeight: FontWeight.bold,
                                color: isWriter
                                    ? AppTheme.primaryColor
                                    : AppTheme.youColor,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              letter.writerNickname!,
                              style: TextStyle(
                                fontSize: AppType.body,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              '보낸 사람',
                              style: TextStyle(
                                fontSize: AppType.caption,
                                color: AppTheme.textHint,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.xl),
                  ],

                  // Title
                  Text(
                    letter.title,
                    style: TextStyle(
                      fontSize: AppType.heading,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),

                  // Delivery date
                  Text(
                    DateFormat(
                      'yyyy년 M월 d일 HH:mm',
                    ).format(letter.deliveryDate.toLocal()),
                    style: TextStyle(
                      fontSize: AppType.sub,
                      color: AppTheme.textSecondary,
                    ),
                  ),

                  Divider(color: AppTheme.borderColor, height: 32),

                  // Content
                  Text(
                    letter.content ?? '',
                    style: TextStyle(
                      fontSize: AppType.body,
                      height: 2.0,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 40),

                  // Heart decoration
                  Center(
                    child: Icon(
                      Icons.favorite,
                      color: isWriter
                          ? AppTheme.primaryColor
                          : AppTheme.youColor,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: AppSpace.lg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CountdownUnit extends StatelessWidget {
  final String value;
  final String label;

  const _CountdownUnit({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: AppType.display,
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryColor,
          ),
        ),
        const SizedBox(height: AppSpace.xxs),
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
}
