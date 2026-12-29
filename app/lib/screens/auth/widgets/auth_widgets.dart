import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../widgets/common/pair_mark.dart';
import '../../../widgets/cute/mood_face.dart';
import '../../../widgets/cute/motion.dart';
import '../../../core/design_tokens.dart';

/// 로그인·가입 화면 머리: 표식, 제목, 한 줄 설명.
class AuthHero extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool compact;

  const AuthHero({
    super.key,
    required this.title,
    required this.subtitle,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        PairMark(size: compact ? 52 : 72),
        SizedBox(height: compact ? 12 : 20),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: compact ? 24 : 32,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: AppType.sub,
            height: 1.5,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// 에러 메시지: 슬픈 얼굴 + 좌우로 흔들리며 등장.
class ErrorBanner extends StatelessWidget {
  final String message;
  const ErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(message),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      builder: (_, v, child) => Transform.translate(
        offset: Offset(math.sin(v * math.pi * 5) * 8 * (1 - v), 0),
        child: Opacity(opacity: v.clamp(0, 1), child: child),
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: AppTheme.errorColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        child: Row(
          children: [
            const MoodFace(moodKey: 'sad', size: 32),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: AppType.sub,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.errorColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 비밀번호 강도 막대(약함/보통/좋아요). 6자 미만이면 0칸.
class PasswordStrengthBar extends StatelessWidget {
  final String password;
  const PasswordStrengthBar({super.key, required this.password});

  int get _level {
    if (password.length < 6) return 0;
    var score = 1;
    if (password.length >= 10) score++;
    if (RegExp(r'[A-Za-z]').hasMatch(password) &&
        RegExp(r'\d').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score++;
    return score.clamp(1, 3);
  }

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) return const SizedBox.shrink();
    final level = _level;
    const labels = ['6자 이상 입력해주세요', '조금 약해요', '괜찮아요', '아주 좋아요'];
    final colors = [
      AppTheme.textHint,
      AppTheme.peach,
      AppTheme.butter,
      AppTheme.mint,
    ];
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm, left: AppSpace.xs),
      child: Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 6,
                decoration: BoxDecoration(
                  color: i < level ? colors[level] : AppTheme.borderColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            if (i < 2) const SizedBox(width: AppSpace.xs),
          ],
          const SizedBox(width: AppSpace.md),
          Text(
            labels[level],
            style: TextStyle(
              fontSize: AppType.caption,
              fontWeight: FontWeight.w600,
              color: colors[level],
            ),
          ),
        ],
      ),
    );
  }
}

/// 눌림 반응이 있는 메인 버튼(로딩 스피너 포함).
class AuthPrimaryButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return PressScale(
      pressedScale: 0.97,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        child: SizedBox(
          height: 54,
          child: PressScale(
            child: ElevatedButton(
              onPressed: onPressed,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: loading
                    ? SizedBox(
                        key: ValueKey('loading'),
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: AppTheme.onPrimary,
                        ),
                      )
                    : Text(label, key: const ValueKey('label')),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
