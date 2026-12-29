import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/top_snackbar.dart';
import '../../widgets/banner_ad_widget.dart';
import '../../providers/auth_provider.dart';
import '../../providers/couple_provider.dart';
import '../../providers/inquiry_provider.dart';
import '../../providers/letter_provider.dart';
import '../couple/invite_code_dialog.dart';
import '../../widgets/cute/profile_avatar.dart';
import '../../widgets/soft_ui.dart';
import '../../widgets/cute/sticker.dart';
import '../../widgets/cute/mood_face.dart';
import '../../widgets/cute/motion.dart';
import 'inquiry_screen.dart';
import 'notification_settings_screen.dart';
import 'privacy_policy_screen.dart';
import 'profile_edit_screen.dart';
import 'account_screen.dart';
import 'widgets/menu_widgets.dart';
import '../../widgets/common/confirm_dialog.dart';

final _appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return 'v${info.version}+${info.buildNumber}';
});

class MoreScreen extends ConsumerStatefulWidget {
  const MoreScreen({super.key});

  @override
  ConsumerState<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends ConsumerState<MoreScreen> {
  @override
  void initState() {
    super.initState();
    // 화면 진입 시 미확인 문의 수 갱신 (빌드마다가 아닌 1회만)
    Future.microtask(() {
      ref.read(unreadInquiryCountProvider.notifier).fetch();
    });
  }

  Future<void> _editPartnerName(BuildContext context, String? current) async {
    final controller = TextEditingController(text: current ?? '');
    try {
      final name = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('상대방 이름/애칭'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 20,
            decoration: const InputDecoration(hintText: '예: 자기, 지수'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('저장'),
            ),
          ],
        ),
      );
      if (name == null || !context.mounted) return;
      final ok = await ref
          .read(coupleProvider.notifier)
          .updatePartnerName(name);
      if (context.mounted) {
        showTopSnackBar(context, ok ? '저장되었습니다' : '저장에 실패했습니다', isError: !ok);
      }
    } finally {
      controller.dispose();
    }
  }

  void _showAppInfo(BuildContext context) async {
    final info = await PackageInfo.fromPlatform();
    final version = '${info.version}+${info.buildNumber}';
    if (!context.mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.favorite, color: AppTheme.onPrimary, size: 20),
            ),
            const SizedBox(width: 12),
            const Text('우리연애', style: TextStyle(fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _InfoRow(label: '버전', value: version),
            const SizedBox(height: 8),
            const _InfoRow(label: '개발', value: '지니'),
            const SizedBox(height: 16),
            Text(
              '커플을 위한 올인원 앱\n함께하는 모든 순간을 기록하세요.',
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  void _openInquiry(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const InquiryScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final coupleState = ref.watch(coupleProvider);
    final unreadLetters = ref.watch(unreadLettersCountProvider);
    final unreadInquiries = ref.watch(unreadInquiryCountProvider);
    final partner = coupleState.couple?.getPartner(user?.id ?? '');
    final isSolo = ref.watch(isSoloProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('더보기')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Profile Card
            CartoonShadow(
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ProfileEditScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(gradient: AppTheme.heroGradient),
                    child: Row(
                      children: [
                        ProfileAvatar(
                          imageUrl: user?.profileImage,
                          seed: user?.id ?? user?.nickname ?? '',
                          size: 68,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.nickname ?? '사용자',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user?.email ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _RelationChip(
                                partnerName: coupleState.couple
                                    ?.partnerDisplayName(
                                      user?.id ?? '',
                                      fallback: '',
                                    ),
                                connected: partner != null,
                                daysTogether: ref.watch(daysSinceStartProvider),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: AppTheme.textHint,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 상대방 없을 때 초대 코드
            if (partner == null && coupleState.couple != null) ...[
              CartoonCard(
                color: AppTheme.primaryColor.withValues(alpha: 0.05),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.person_add,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '상대방을 초대하세요',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isSolo
                                  ? '초대 코드로 연결하면 먼저 남긴 기록을 함께 봐요'
                                  : '초대 코드를 공유하여 다시 연결하세요',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            if (isSolo) ...[
                              const SizedBox(height: 6),
                              GestureDetector(
                                onTap: () => _editPartnerName(
                                  context,
                                  coupleState.couple?.pendingPartnerName,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        '상대 이름: ${coupleState.couple?.pendingPartnerName ?? '미설정'}',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.primaryColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.edit_rounded,
                                      size: 13,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      FilledButton(
                        onPressed: () => showInviteCodeDialog(
                          context,
                          coupleState.couple!.inviteCode,
                        ),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                        ),
                        child: const Text(
                          '코드 보기',
                          style: TextStyle(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 기능 그리드 (하는 일별로 묶음)
            const SectionTitle(title: '기록'),
            _FeatureGrid(
              children: [
                _GridTile(
                  label: '일기',
                  background: AppTheme.mintSoft,
                  icon: Icon(
                    Icons.menu_book_rounded,
                    color: AppTheme.mint,
                    size: 30,
                  ),
                  onTap: () => context.push('/diary'),
                ),
                _GridTile(
                  label: '편지함',
                  background: AppTheme.lavenderSoft,
                  badge: unreadLetters,
                  icon: const Sticker(StickerKind.gift, size: 34),
                  onTap: () => context.push('/letter'),
                ),
                _GridTile(
                  label: '다툼 기록',
                  background: AppTheme.mintSoft,
                  icon: const MoodFace(moodKey: 'angry', size: 38),
                  onTap: () => context.push('/fight'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const SectionTitle(title: '함께 놀기'),
            _FeatureGrid(
              children: [
                _GridTile(
                  label: '오늘의 질문',
                  background: AppTheme.skySoft,
                  icon: Icon(Icons.quiz_rounded, color: AppTheme.sky, size: 30),
                  onTap: () => context.push('/question'),
                ),
                _GridTile(
                  label: '오늘의 운세',
                  background: AppTheme.butterSoft,
                  icon: const Sticker(StickerKind.sparkle, size: 34),
                  onTap: () => context.push('/fortune'),
                ),
                if (!isSolo)
                  _GridTile(
                    label: '그림 보내기',
                    background: AppTheme.mintSoft,
                    icon: Icon(
                      Icons.brush_rounded,
                      color: AppTheme.mint,
                      size: 30,
                    ),
                    onTap: () => context.push('/doodle'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const SectionTitle(title: '추억과 계획'),
            _FeatureGrid(
              children: [
                _GridTile(
                  label: '기념일',
                  background: AppTheme.primarySoft,
                  icon: Icon(
                    Icons.celebration_rounded,
                    color: AppTheme.primaryColor,
                    size: 30,
                  ),
                  onTap: () => context.push('/anniversary'),
                ),
                _GridTile(
                  label: '위시리스트',
                  background: AppTheme.peachSoft,
                  icon: const Sticker(StickerKind.heart, size: 32),
                  onTap: () => context.push('/wishlist'),
                ),
                _GridTile(
                  label: '포토맵',
                  background: AppTheme.primarySoft,
                  icon: const Sticker(StickerKind.pin, size: 32),
                  onTap: () => context.push('/photo-map'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const SizedBox(height: 8),

            // Banner Ad
            BannerAdWidget(adUnitId: AppConstants.adMobMoreBanner),
            const SizedBox(height: 16),

            // Settings
            const SectionTitle(title: '설정'),
            CartoonCard(
              child: Column(
                children: [
                  MenuTile(
                    icon: Icons.palette_outlined,
                    title: '화면과 색',
                    subtitle: '두 사람의 색, 어두운 화면',
                    color: AppTheme.usColor,
                    onTap: () => context.push('/appearance'),
                  ),
                  const Divider(height: 1, indent: 72),
                  MenuTile(
                    icon: Icons.notifications_outlined,
                    title: '알림 설정',
                    subtitle: '알림을 관리하세요',
                    color: AppTheme.sky,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NotificationSettingsScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1, indent: 72),
                  MenuTile(
                    icon: Icons.help_outline,
                    title: '문의하기',
                    subtitle: '버그 신고 및 건의사항',
                    color: AppTheme.mint,
                    badge: unreadInquiries,
                    onTap: () => _openInquiry(context),
                  ),
                  const Divider(height: 1, indent: 72),
                  MenuTile(
                    icon: Icons.shield_outlined,
                    title: '개인정보처리방침',
                    subtitle: '개인정보 보호 정책 확인',
                    color: AppTheme.sky,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PrivacyPolicyScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1, indent: 72),
                  MenuTile(
                    icon: Icons.info_outline,
                    title: '앱 정보',
                    subtitle: ref.watch(_appVersionProvider).value ?? '',
                    color: AppTheme.textSecondary,
                    onTap: () => _showAppInfo(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Account
            const SectionTitle(title: '계정'),
            CartoonCard(
              child: MenuTile(
                icon: Icons.manage_accounts_outlined,
                title: '계정 관리',
                subtitle: '계정 연동 · 커플 해제 · 회원탈퇴',
                color: AppTheme.lavender,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AccountScreen()),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),

            // Logout button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final confirm = await showConfirmDialog(
                    context,
                    title: '로그아웃',
                    message: '정말 로그아웃할까요?',
                    confirmLabel: '로그아웃',
                    destructive: true,
                  );

                  if (confirm == true) {
                    await ref.read(authProvider.notifier).logout();
                    if (context.mounted) {
                      context.go('/login');
                    }
                  }
                },
                icon: Icon(Icons.logout, color: AppTheme.errorColor),
                label: Text(
                  '로그아웃',
                  style: TextStyle(color: AppTheme.errorColor),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: AppTheme.errorColor),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

// Section Title
class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

// Menu Tile Widget
class _RelationChip extends StatelessWidget {
  final String? partnerName;
  final bool connected;
  final int? daysTogether;

  const _RelationChip({
    required this.partnerName,
    required this.connected,
    required this.daysTogether,
  });

  @override
  Widget build(BuildContext context) {
    final hasName = partnerName != null && partnerName!.isNotEmpty;
    final label = connected
        ? '${hasName ? partnerName : '우리'} · D+${daysTogether ?? '-'}'
        : hasName
        ? '$partnerName 연결 대기 중'
        : '상대방 연결 대기 중';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            connected ? Icons.favorite_rounded : Icons.hourglass_top_rounded,
            size: 13,
            color: AppTheme.primaryColor,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.primaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 더보기 그리드 한 칸: 스티커 아이콘 + 이름.
class _GridTile extends StatelessWidget {
  final String label;
  final Widget icon;
  final Color background;
  final int badge;
  final VoidCallback onTap;

  const _GridTile({
    required this.label,
    required this.icon,
    required this.background,
    required this.onTap,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Bouncy(
      onTap: onTap,
      pressedScale: 0.92,
      child: Container(
        decoration: AppTheme.cardDecoration(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Badge(
              isLabelVisible: badge > 0,
              label: Text(badge > 9 ? '9+' : '$badge'),
              backgroundColor: AppTheme.primaryColor,
              child: Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: background,
                  shape: BoxShape.circle,
                ),
                child: icon,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// 3칸짜리 기능 타일 묶음.
class _FeatureGrid extends StatelessWidget {
  final List<Widget> children;
  const _FeatureGrid({required this.children});

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      childAspectRatio: 0.92,
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      children: children,
    );
  }
}
