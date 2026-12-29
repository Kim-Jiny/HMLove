import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../widgets/common/content_frame.dart';
import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../core/top_snackbar.dart';
import '../../providers/auth_provider.dart';
import '../../providers/couple_provider.dart';
import '../../providers/session_reset.dart';
import '../../widgets/soft_ui.dart';
import 'social_link_screen.dart';
import 'widgets/menu_widgets.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';

/// 계정 연동과, 되돌리기 어려운 동작(커플 해제·회원탈퇴)을 모은 화면.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  Future<void> _showDeleteAccount(BuildContext context, WidgetRef ref) async {
    // 1단계: 기본 확인
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: AppTheme.errorColor,
              size: 24,
            ),
            SizedBox(width: AppSpace.sm),
            Text('회원탈퇴'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '정말로 탈퇴하시겠습니까?\n\n탈퇴 시 다음 데이터가 모두 삭제됩니다:',
              style: TextStyle(height: 1.5),
            ),
            SizedBox(height: AppSpace.md),
            _DeleteItem('프로필 정보'),
            _DeleteItem('채팅 메시지'),
            _DeleteItem('피드 및 댓글'),
            _DeleteItem('캘린더 일정'),
            _DeleteItem('사진'),
            _DeleteItem('편지'),
            _DeleteItem('기분 · 다툼 · 운세 기록'),
            _DeleteItem('위시리스트 · 질문 기록'),
            SizedBox(height: AppSpace.md),
            Text(
              '이 작업은 되돌릴 수 없습니다.',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.errorColor,
              ),
            ),
          ],
        ),
        actions: [
          PressScale(
            child: TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('취소'),
            ),
          ),
          PressScale(
            child: TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('다음', style: TextStyle(color: AppTheme.errorColor)),
            ),
          ),
        ],
      ),
    );

    if (step1 != true || !context.mounted) return;

    // 2단계: "탈퇴" 입력 확인
    final controller = TextEditingController();
    final bool? step2;
    try {
      step2 = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          return StatefulBuilder(
            builder: (ctx, setState) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                '최종 확인',
                style: TextStyle(
                  color: AppTheme.errorColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '확인을 위해 아래에 "탈퇴"를 입력해주세요.',
                    style: TextStyle(height: 1.5),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: '탈퇴',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                PressScale(
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('취소'),
                  ),
                ),
                PressScale(
                  child: FilledButton(
                    onPressed: controller.text.trim() == '탈퇴'
                        ? () => Navigator.pop(ctx, true)
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.errorColor,
                    ),
                    child: const Text('회원탈퇴'),
                  ),
                ),
              ],
            ),
          );
        },
      );
    } finally {
      controller.dispose();
    }

    if (step2 != true || !context.mounted) return;

    // 실제 탈퇴 실행
    try {
      final dio = ref.read(dioProvider);
      await dio.delete('/auth/account');
      await ref.read(authProvider.notifier).logout();
      if (context.mounted) {
        context.go('/login');
        showTopSnackBar(context, '회원탈퇴가 완료되었습니다');
      }
    } catch (e) {
      if (context.mounted) {
        showTopSnackBar(context, '회원탈퇴에 실패했습니다', isError: true);
      }
    }
  }

  Future<void> _showLeaveCouple(BuildContext context, WidgetRef ref) async {
    // 서버에서 현재 커플 멤버 수 확인
    int memberCount = 2;
    try {
      final dio = ref.read(dioProvider);
      final res = await dio.get('/couple/members');
      memberCount =
          (res.data as Map<String, dynamic>)['memberCount'] as int? ?? 2;
    } catch (_) {}

    final isLastMember = memberCount <= 1;
    final isSolo = ref.read(currentUserProvider)?.isSolo ?? false;

    if (!context.mounted) return;

    // 1단계: 기본 확인
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.heart_broken, color: AppTheme.errorColor, size: 24),
            const SizedBox(width: AppSpace.sm),
            const Text('커플 해제'),
          ],
        ),
        content: Text(
          isSolo
              ? '아직 상대방이 연결되지 않았어요.\n해제하면 그동안 남긴 모든 기록이 삭제됩니다.'
              : isLastMember
              ? '상대방이 이미 커플을 해제한 상태입니다.\n커플 해제 시 모든 데이터가 삭제됩니다.'
              : '커플 연결을 해제하시겠습니까?\n상대방은 해제 전까지 데이터를 볼 수 있습니다.',
        ),
        actions: [
          PressScale(
            child: TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('취소'),
            ),
          ),
          PressScale(
            child: TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('다음', style: TextStyle(color: AppTheme.errorColor)),
            ),
          ),
        ],
      ),
    );

    if (step1 != true || !context.mounted) return;

    if (isLastMember) {
      // 2단계: 데이터 삭제 경고 (마지막 멤버일 때만)
      final step2 = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: AppTheme.errorColor,
                size: 28,
              ),
              const SizedBox(width: AppSpace.sm),
              Text('데이터 삭제 경고', style: TextStyle(color: AppTheme.errorColor)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '다음 데이터가 모두 영구적으로 삭제됩니다:',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              SizedBox(height: AppSpace.md),
              _DeleteItem('채팅 메시지'),
              _DeleteItem('피드 및 댓글'),
              _DeleteItem('캘린더 일정'),
              _DeleteItem('사진 및 포토맵'),
              _DeleteItem('편지'),
              _DeleteItem('기분 기록'),
              _DeleteItem('다툼 기록'),
              _DeleteItem('운세 기록'),
              _DeleteItem('위시리스트'),
              _DeleteItem('질문 기록'),
              SizedBox(height: AppSpace.md),
              Text(
                '이 작업은 되돌릴 수 없습니다.',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.errorColor,
                ),
              ),
            ],
          ),
          actions: [
            PressScale(
              child: TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('취소'),
              ),
            ),
            PressScale(
              child: TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  '그래도 해제',
                  style: TextStyle(color: AppTheme.errorColor),
                ),
              ),
            ),
          ],
        ),
      );

      if (step2 != true || !context.mounted) return;

      // 3단계: 최종 확인 - "해제" 입력
      final controller = TextEditingController();
      final bool? step3;
      try {
        step3 = await showDialog<bool>(
          context: context,
          builder: (ctx) {
            return StatefulBuilder(
              builder: (ctx, setState) => AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: Text(
                  '최종 확인',
                  style: TextStyle(
                    color: AppTheme.errorColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '정말로 커플을 해제하고 모든 데이터를 삭제하시겠습니까?\n\n확인을 위해 아래에 "해제"를 입력해주세요.',
                      style: TextStyle(height: 1.5),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    TextField(
                      controller: controller,
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: '해제',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
                actions: [
                  PressScale(
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('취소'),
                    ),
                  ),
                  PressScale(
                    child: FilledButton(
                      onPressed: controller.text.trim() == '해제'
                          ? () => Navigator.pop(ctx, true)
                          : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.errorColor,
                      ),
                      child: const Text('커플 해제'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      } finally {
        controller.dispose();
      }

      if (step3 != true || !context.mounted) return;
    }

    // 실제 해제 실행
    final success = await ref.read(coupleProvider.notifier).leaveCouple();
    if (context.mounted) {
      if (success) {
        // 커플 해제 시 이전 커플의 피드·사진·캘린더 등 잔존 데이터 초기화
        resetFeatureProviders(ref);
        context.go('/couple-connect');
      } else {
        showTopSnackBar(context, '커플 해제에 실패했습니다', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('계정 관리')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.page),
        children: [
          CartoonCard(
            child: MenuTile(
              icon: Icons.link,
              title: '계정 연동',
              subtitle: '구글·애플·카카오 계정 연결',
              color: AppTheme.lavender,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const ContentFrame(child: SocialLinkScreen()),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpace.xxl),
          const SectionTitle(title: '주의가 필요한 작업'),
          CartoonCard(
            child: Column(
              children: [
                MenuTile(
                  icon: Icons.heart_broken_outlined,
                  title: '커플 해제',
                  subtitle: '커플 연결을 해제합니다',
                  color: AppTheme.errorColor,
                  onTap: () => _showLeaveCouple(context, ref),
                ),
                const Divider(height: 1, indent: 72),
                MenuTile(
                  icon: Icons.person_off_outlined,
                  title: '회원탈퇴',
                  subtitle: '계정과 모든 데이터를 삭제합니다',
                  color: AppTheme.textSecondary,
                  onTap: () => _showDeleteAccount(context, ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeleteItem extends StatelessWidget {
  final String text;
  const _DeleteItem(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(
        children: [
          Icon(Icons.close, size: 14, color: AppTheme.errorColor),
          const SizedBox(width: AppSpace.sm),
          Text(text, style: const TextStyle(fontSize: AppType.sub)),
        ],
      ),
    );
  }
}

/// 프로필 카드의 연애 상태 칩: "OO · D+123" 또는 "연결 대기 중".
