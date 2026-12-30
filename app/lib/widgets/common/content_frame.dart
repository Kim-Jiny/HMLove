import 'package:flutter/material.dart';

/// 펼친 폴더블·태블릿에서 화면이 끝까지 늘어나지 않게 하는 규칙.
abstract final class WideLayout {
  /// 한 단짜리 화면의 최대 폭.
  static const content = 640.0;

  /// 두 단 화면의 최대 폭.
  static const twoPaneContent = 1040.0;

  /// 이 폭부터 오늘·일정 화면을 두 단으로 나눈다.
  static const twoPaneFrom = 840.0;

  static bool isTwoPane(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= twoPaneFrom;
}

/// [maxWidth] 보다 넓으면 화면을 그 폭으로 가운데에 놓는다.
/// 안쪽의 MediaQuery 폭도 함께 줄여서, 화면 폭 비율로 잡은 크기가 맞게 나온다.
class ContentFrame extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ContentFrame({
    super.key,
    required this.child,
    this.maxWidth = WideLayout.content,
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final wide = media.size.width > maxWidth;
    final width = wide ? maxWidth : media.size.width;
    // 접었다 펼 때 화면 상태가 유지되도록 구조는 폭과 상관없이 같다.
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: SizedBox(
          width: wide ? maxWidth : double.infinity,
          child: MediaQuery(
            data: media.copyWith(size: Size(width, media.size.height)),
            child: child,
          ),
        ),
      ),
    );
  }
}
