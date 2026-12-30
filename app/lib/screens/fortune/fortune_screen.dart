import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'dart:math' as math;

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../widgets/banner_ad_widget.dart';
import '../../providers/ad_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/couple_provider.dart';
import '../../providers/fortune_provider.dart';
import '../../widgets/cute/mood_face.dart';
import '../../widgets/soft_ui.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';

class FortuneScreen extends ConsumerStatefulWidget {
  const FortuneScreen({super.key});

  @override
  ConsumerState<FortuneScreen> createState() => _FortuneScreenState();
}

class _FortuneScreenState extends ConsumerState<FortuneScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  RewardedAd? _rewardedAd;
  bool _isAdLoading = false;

  /// 광고를 보고(또는 광고 제거 유저가) 운세 생성을 요청한 상태.
  /// 생성이 실패해도 이미 광고 보상을 받았으므로 재시도는 광고 없이 바로 생성한다.
  bool _pendingGenerate = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _scaleAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.elasticOut,
    );

    Future.microtask(() {
      final state = ref.read(fortuneProvider);
      if (state.fortune != null) {
        _animController.forward();
      } else if (state.exists == false) {
        _loadRewardedAd();
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    _rewardedAd?.dispose();
    super.dispose();
  }

  void _loadRewardedAd() {
    if (_isAdLoading || _rewardedAd != null) return;
    setState(() => _isAdLoading = true);

    RewardedAd.load(
      adUnitId: AppConstants.adMobFortuneRewarded,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          if (mounted) {
            setState(() {
              _rewardedAd = ad;
              _isAdLoading = false;
            });
          } else {
            ad.dispose();
          }
        },
        onAdFailedToLoad: (error) {
          debugPrint('Rewarded ad failed to load: $error');
          if (mounted) {
            setState(() => _isAdLoading = false);
          }
        },
      ),
    );
  }

  void _showRewardedAd() {
    if (_rewardedAd == null) return;

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (mounted) {
          setState(() => _rewardedAd = null);
          _loadRewardedAd();
        } else {
          _rewardedAd = null;
        }
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (mounted) {
          setState(() => _rewardedAd = null);
          _loadRewardedAd();
        } else {
          _rewardedAd = null;
        }
      },
    );

    _rewardedAd!.show(
      onUserEarnedReward: (ad, reward) {
        _generateFortune();
      },
    );
  }

  Future<void> _generateFortune() async {
    setState(() => _pendingGenerate = true);
    await ref.read(fortuneProvider.notifier).generateFortune();
    if (!mounted) return;
    if (ref.read(fortuneProvider).fortune != null) {
      _pendingGenerate = false;
      _animController.forward(from: 0);
    }
  }

  /// 에러 화면의 "다시 시도": 보상을 이미 받았다면 광고 없이 생성부터 다시.
  Future<void> _retry() {
    return _pendingGenerate ? _generateFortune() : _checkFortune();
  }

  Future<void> _checkFortune() async {
    await ref.read(fortuneProvider.notifier).checkTodayFortune();
    if (mounted) {
      final state = ref.read(fortuneProvider);
      if (state.fortune != null) {
        _animController.forward(from: 0);
      } else if (state.exists == false && _rewardedAd == null) {
        _loadRewardedAd();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fortuneState = ref.watch(fortuneProvider);
    final fortune = fortuneState.fortune;

    return Scaffold(
      appBar: AppBar(title: const Text('오늘의 커플 운세')),
      body: RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: _retry,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: fortuneState.isLoading
              ? _buildLoadingState()
              : fortune != null
              ? _buildFortuneContent(fortune)
              : fortuneState.error != null
              ? _buildErrorState(fortuneState.error!)
              : _buildInitialState(fortuneState),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return SizedBox(
      height: MediaQuery.of(context).size.height - 200,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Shimmer circle
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    AppTheme.primaryLight.withValues(alpha: 0.3),
                    AppTheme.primaryColor.withValues(alpha: 0.1),
                    AppTheme.primaryLight.withValues(alpha: 0.3),
                  ],
                ),
              ),
              child: const SkeletonImage(radius: 60),
            ),
            const SizedBox(height: AppSpace.xxl),
            Text(
              _pendingGenerate ? '오늘의 운세를 만들고 있어요' : '운세를 확인하고 있어요',
              style: const TextStyle(
                fontSize: AppType.body,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (_pendingGenerate) ...[
              const SizedBox(height: AppSpace.sm),
              Text(
                '처음 만들 땐 10초 정도 걸릴 수 있어요',
                style: TextStyle(
                  fontSize: AppType.sub,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 운세 조회/생성이 실패했을 때. 처음 화면(광고 버튼)으로 되돌리지 않고
  /// 실패했다는 사실과 재시도를 분명히 보여준다.
  Widget _buildErrorState(String message) {
    return SizedBox(
      height: MediaQuery.of(context).size.height - 200,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxxl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const MoodFace(moodKey: 'sad', size: 96, pop: true),
              const SizedBox(height: AppSpace.xl),
              const Text(
                '운세를 불러오지 못했어요',
                style: TextStyle(
                  fontSize: AppType.title,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppType.sub,
                  height: 1.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              if (_pendingGenerate) ...[
                const SizedBox(height: AppSpace.sm),
                Text(
                  '광고는 이미 보셨으니 다시 보지 않아도 돼요',
                  style: TextStyle(
                    fontSize: AppType.caption,
                    color: AppTheme.mint,
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.xxl),
              PressScale(
                child: ElevatedButton.icon(
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  label: const Text('다시 시도'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.lavender,
                    foregroundColor: AppTheme.onPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInitialState(FortuneState fortuneState) {
    final adsRemoved = ref.watch(adProvider);

    return SizedBox(
      height: MediaQuery.of(context).size.height - 200,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Mystical decoration
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.lavender.withValues(alpha: 0.1),
                    AppTheme.lavender.withValues(alpha: 0.03),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Center(
                child: Icon(
                  Icons.auto_awesome,
                  size: 56,
                  color: AppTheme.lavender,
                ),
              ),
            ),
            const SizedBox(height: AppSpace.xxl),
            Text(
              '오늘의 운세를 확인해보세요',
              style: TextStyle(
                fontSize: AppType.heading,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              adsRemoved ? '둘만의 특별한 운세가 기다리고 있어요' : '짧은 광고를 보고 오늘의 운세를 확인하세요',
              style: TextStyle(
                fontSize: AppType.sub,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpace.xxxl),
            if (adsRemoved)
              // 광고 제거 유저: 바로 생성
              PressScale(
                child: ElevatedButton.icon(
                  onPressed: _generateFortune,
                  icon: const Icon(Icons.auto_awesome, size: 20),
                  label: const Text('운세 확인하기'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.lavender,
                    foregroundColor: AppTheme.onPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.xxxl,
                      vertical: AppSpace.lg,
                    ),
                  ),
                ),
              )
            else
              // 광고 시청 필요
              PressScale(
                child: ElevatedButton.icon(
                  onPressed: (_rewardedAd != null) ? _showRewardedAd : null,
                  icon: Icon(
                    _isAdLoading
                        ? Icons.hourglass_top
                        : Icons.play_circle_outline,
                    size: 20,
                  ),
                  label: Text(
                    _isAdLoading
                        ? '광고 준비 중...'
                        : _rewardedAd != null
                        ? '광고 보고 운세 확인하기'
                        : '광고를 불러오지 못했어요',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.lavender,
                    foregroundColor: AppTheme.onPrimary,
                    disabledBackgroundColor: AppTheme.borderColor,
                    disabledForegroundColor: AppTheme.textHint,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.xxxl,
                      vertical: AppSpace.lg,
                    ),
                  ),
                ),
              ),
            // 광고 로드 실패 시 재시도
            if (!adsRemoved && _rewardedAd == null && !_isAdLoading)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.md),
                child: PressScale(
                  child: TextButton(
                    onPressed: _loadRewardedAd,
                    child: Text(
                      '다시 시도',
                      style: TextStyle(color: AppTheme.lavender),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFortuneContent(dynamic fortune) {
    final luckyScore = fortune.luckyScore ?? 0;

    return ScaleTransition(
      scale: _scaleAnimation,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.md,
        ),
        child: Column(
          children: [
            // Lucky Score Card
            CartoonCard(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpace.xxl),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: [AppTheme.lavender, AppTheme.lavender],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  children: [
                    const Text(
                      '오늘의 럭키 점수',
                      style: TextStyle(
                        fontSize: AppType.sub,
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    // Circular progress
                    SizedBox(
                      width: 120,
                      height: 120,
                      child: CustomPaint(
                        painter: _CircularScorePainter(
                          score: luckyScore.toDouble(),
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          progressColor: AppTheme.onPrimary,
                        ),
                        child: Center(
                          child: Text(
                            '$luckyScore',
                            style: TextStyle(
                              fontSize: AppType.hero,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                    Text(
                      _getScoreLabel(luckyScore),
                      style: TextStyle(
                        fontSize: AppType.body,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpace.md),

            // Banner Ad
            BannerAdWidget(adUnitId: AppConstants.adMobFortuneBanner),
            const SizedBox(height: AppSpace.md),

            // General Luck
            _FortuneCard(
              icon: Icons.stars_outlined,
              iconColor: AppTheme.peach,
              title: '종합 운세',
              content: fortune.generalLuck ?? '정보를 불러올 수 없습니다',
            ),
            const SizedBox(height: AppSpace.sm),

            // Couple Luck
            _FortuneCard(
              icon: Icons.favorite_outlined,
              iconColor: AppTheme.primaryColor,
              title: '커플 운세',
              content: fortune.coupleLuck ?? '정보를 불러올 수 없습니다',
            ),
            const SizedBox(height: AppSpace.sm),

            // Date Tip
            _FortuneCard(
              icon: Icons.restaurant_outlined,
              iconColor: AppTheme.mint,
              title: '데이트 팁',
              content: fortune.dateTip ?? '정보를 불러올 수 없습니다',
            ),
            const SizedBox(height: AppSpace.sm),

            // Personal Fortunes
            if (fortune.user1Luck != null || fortune.user2Luck != null) ...[
              const SizedBox(height: AppSpace.xs),
              _buildPersonalFortunes(fortune),
              const SizedBox(height: AppSpace.xs),
            ],

            // Caution
            _FortuneCard(
              icon: Icons.warning_amber_outlined,
              iconColor: AppTheme.errorColor,
              title: '주의사항',
              content: fortune.caution ?? '정보를 불러올 수 없습니다',
            ),
            const SizedBox(height: AppSpace.xxl),
          ],
        ),
      ),
    );
  }

  Widget _buildPersonalFortunes(dynamic fortune) {
    final currentUserId = ref.read(currentUserProvider)?.id;
    final couple = ref.read(coupleProvider).couple;

    // 현재 유저와 파트너 이름 매칭
    String myName = '나';
    String partnerName = '상대방';
    String? myLuck;
    String? partnerLuck;

    if (couple != null && currentUserId != null) {
      for (final user in couple.users) {
        if (user.id == currentUserId) {
          myName = user.nickname;
        } else {
          partnerName = user.nickname;
        }
      }
    }

    if (fortune.user1Id == currentUserId) {
      myLuck = fortune.user1Luck;
      partnerLuck = fortune.user2Luck;
    } else {
      myLuck = fortune.user2Luck;
      partnerLuck = fortune.user1Luck;
    }

    return Column(
      children: [
        if (myLuck != null)
          _FortuneCard(
            icon: Icons.person,
            iconColor: AppTheme.sky,
            title: '$myName의 오늘 운세',
            content: myLuck,
          ),
        if (myLuck != null && partnerLuck != null)
          const SizedBox(height: AppSpace.sm),
        if (partnerLuck != null)
          _FortuneCard(
            icon: Icons.person_outline,
            iconColor: AppTheme.primaryColor,
            title: '$partnerName의 오늘 운세',
            content: partnerLuck,
          ),
      ],
    );
  }

  String _getScoreLabel(int score) {
    if (score >= 90) return '최고의 하루!';
    if (score >= 75) return '좋은 하루가 될 거예요';
    if (score >= 60) return '무난한 하루';
    if (score >= 40) return '조금 주의가 필요해요';
    return '서로 배려가 필요한 날';
  }
}

class _FortuneCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String content;

  const _FortuneCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.content,
  });

  @override
  Widget build(BuildContext context) {
    return CartoonCard(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: AppSpace.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: AppType.sub,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    content,
                    style: TextStyle(
                      fontSize: AppType.sub,
                      color: AppTheme.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircularScorePainter extends CustomPainter {
  final double score;
  final Color backgroundColor;
  final Color progressColor;

  _CircularScorePainter({
    required this.score,
    required this.backgroundColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;
    const strokeWidth = 8.0;

    // Background arc
    final bgPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi,
      false,
      bgPaint,
    );

    // Progress arc
    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final sweepAngle = 2 * math.pi * (score / 100);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CircularScorePainter oldDelegate) {
    return oldDelegate.score != score;
  }
}
