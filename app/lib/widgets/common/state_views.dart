import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../cute/mood_face.dart';
import 'pair_mark.dart';
import '../../core/design_tokens.dart';
import '../cute/motion.dart';

/// 목록이 비었을 때의 공통 화면: 그림 + 한 줄 제목 + 설명.
///
/// 당겨서 새로고침이 동작하도록 항상 스크롤 가능하다.
class EmptyState extends StatelessWidget {
  final Widget? art;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.title,
    this.art,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.xxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(child: art ?? const PairMark(size: 56)),
                  const SizedBox(height: AppSpace.lg),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppType.body,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  if (message != null) ...[
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      message!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: AppType.sub,
                        height: 1.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                  if (actionLabel != null) ...[
                    const SizedBox(height: AppSpace.lg),
                    PressScale(
                      child: OutlinedButton(
                        onPressed: onAction,
                        child: Text(actionLabel!),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 불러오기 실패 화면. 항상 '다시 시도' 버튼을 둔다.
class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorState({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      art: const MoodFace(moodKey: 'sad', size: 72, pop: true),
      title: '불러오지 못했어요',
      message: message,
      actionLabel: '다시 시도',
      onAction: onRetry,
    );
  }
}
