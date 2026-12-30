import 'package:flutter/material.dart';

import '../../core/design_tokens.dart';
import '../../core/theme.dart';

/// 안에 있는 [SkeletonBox] 위로 빛이 한 번씩 지나간다.
/// '동작 줄이기' 를 켜면 멈춘 상태로 보여준다.
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = AppTheme.textPrimary.withValues(alpha: 0.07);
    final shine = AppTheme.textPrimary.withValues(alpha: 0.02);
    return Semantics(
      label: '불러오는 중',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _c,
          child: widget.child,
          builder: (_, child) => ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (rect) {
              final x = _c.value * 4 - 2; // 화면 밖 왼쪽에서 밖 오른쪽으로
              return LinearGradient(
                begin: Alignment(x - 1, -0.3),
                end: Alignment(x + 1, 0.3),
                colors: [base, shine, base],
              ).createShader(rect);
            },
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 뼈대 한 조각. [Shimmer] 안에서 쓴다.
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double? height;
  final double radius;

  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.radius = AppSpace.sm,
  });

  const SkeletonBox.circle(double size, {super.key})
    : width = size,
      height = size,
      radius = size;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFF000000), // 색은 Shimmer 가 덮어쓴다
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// 사진 한 장이 불러와지는 자리.
class SkeletonImage extends StatelessWidget {
  final double radius;
  const SkeletonImage({super.key, this.radius = 0});

  @override
  Widget build(BuildContext context) => Shimmer(
    child: SizedBox.expand(child: SkeletonBox(radius: radius)),
  );
}

/// 화면 모양별 뼈대. 실제 배치와 비슷해야 불러온 뒤 덜 흔들린다.
class Skeleton extends StatelessWidget {
  final WidgetBuilder _build;
  final bool _scroll;
  final bool _inset;

  /// [scroll] 이 false 면 목록 안에 끼워 쓴다. 바깥에 이미 여백이 있으면
  /// [inset] 을 false 로.
  const Skeleton._(this._build, {bool scroll = true, bool inset = true})
    : _scroll = scroll,
      _inset = inset;

  /// 아이콘 + 두 줄짜리 목록 (알림, 링크, 검색, 기념일, 설정)
  Skeleton.list({int count = 7, bool scroll = true})
    : this._(
        (_) => Column(children: [for (var i = 0; i < count; i++) _row(i)]),
        scroll: scroll,
      );

  /// 카드가 쌓인 목록 (일기, 편지, 다툼, 위시, 문의)
  Skeleton.cards({
    int count = 4,
    double height = 96,
    bool scroll = true,
    bool inset = true,
  }) : this._(
         (_) => Column(
           children: [
             for (var i = 0; i < count; i++)
               Padding(
                 padding: const EdgeInsets.only(bottom: AppSpace.md),
                 child: SkeletonBox(height: height, radius: AppSpace.lg),
               ),
           ],
         ),
         scroll: scroll,
         inset: inset,
       );

  /// 작성자 + 큰 사진 + 글 (추억, 피드)
  Skeleton.feed({int count = 2})
    : this._(
        (_) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < count; i++) ...const [
              SkeletonBox(width: 96, height: 14),
              SizedBox(height: AppSpace.md),
              AspectRatio(
                aspectRatio: 4 / 3,
                child: SkeletonBox(radius: AppSpace.lg),
              ),
              SizedBox(height: AppSpace.md),
              SkeletonBox(width: 220, height: 14),
              SizedBox(height: AppSpace.xxl),
            ],
          ],
        ),
      );

  /// 세 칸 사진 격자 (모아 보기, 그림 보관함)
  Skeleton.grid({int count = 15, int columns = 3})
    : this._(
        (_) => GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: columns,
          mainAxisSpacing: AppSpace.xxs,
          crossAxisSpacing: AppSpace.xxs,
          children: [
            for (var i = 0; i < count; i++) const SkeletonBox(radius: 0),
          ],
        ),
      );

  /// 좌우로 번갈아 놓인 말풍선
  Skeleton.chat({int count = 7})
    : this._(
        (_) => Column(
          children: [
            for (var i = 0; i < count; i++)
              Align(
                alignment: i % 3 == 0
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                  child: SkeletonBox(
                    width: const [180.0, 132.0, 220.0, 96.0][i % 4],
                    height: 40,
                    radius: AppSpace.xl,
                  ),
                ),
              ),
          ],
        ),
        scroll: false,
      );

  /// 제목과 본문 줄 (편지 읽기, 처리방침, 질문, 운세)
  Skeleton.article({bool scroll = true, bool inset = true})
    : this._(
        (_) => const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(width: 200, height: 24),
            SizedBox(height: AppSpace.xxl),
            SkeletonBox(height: 14),
            SizedBox(height: AppSpace.md),
            SkeletonBox(height: 14),
            SizedBox(height: AppSpace.md),
            SkeletonBox(width: 240, height: 14),
            SizedBox(height: AppSpace.xxxl),
            SkeletonBox(height: 96, radius: AppSpace.lg),
          ],
        ),
        scroll: scroll,
        inset: inset,
      );

  /// 오늘 화면: 두 원, 함께한 날, 버튼, 기다리는 것
  Skeleton.today()
    : this._(
        (_) => Column(
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SkeletonBox.circle(148),
                SizedBox(width: AppSpace.sm),
                SkeletonBox.circle(148),
              ],
            ),
            const SizedBox(height: AppSpace.xl),
            const SkeletonBox(width: 132, height: 40),
            const SizedBox(height: AppSpace.md),
            const SkeletonBox(width: 180, height: 14),
            const SizedBox(height: AppSpace.xxl),
            const SkeletonBox(width: 240, height: 40, radius: AppSpace.xl),
            const SizedBox(height: AppSpace.xxxl),
            for (var i = 0; i < 2; i++) _row(i),
          ],
        ),
      );

  static Widget _row(int i) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
    child: Row(
      children: [
        const SkeletonBox(width: 44, height: 44, radius: AppSpace.md),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 줄 길이를 조금씩 달리해 글처럼 보이게 한다
              FractionallySizedBox(
                widthFactor: const [0.7, 0.55, 0.8, 0.62][i % 4],
                child: const SkeletonBox(height: 14),
              ),
              const SizedBox(height: AppSpace.sm),
              FractionallySizedBox(
                widthFactor: const [0.4, 0.5, 0.35][i % 3],
                child: const SkeletonBox(height: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final body = Shimmer(child: Builder(builder: _build));
    if (!_scroll) {
      if (!_inset) return body;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
        child: body,
      );
    }
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.page,
        vertical: AppSpace.lg,
      ),
      child: body,
    );
  }
}
