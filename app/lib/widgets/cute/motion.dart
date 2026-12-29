import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 눌리면 살짝 작아졌다가, 손을 떼면 튕기며 돌아오는 값. 0 이 평소, 1 이 눌림.
mixin _Springy<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  void _press() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    _c.animateTo(
      1,
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOut,
    );
  }

  void _release() {
    // 아주 짧게 누른 경우에도 작아지는 것이 보이도록 먼저 끝까지 누른다.
    if (_c.value < 0.6 && _c.isAnimating) {
      _c
          .animateTo(1, duration: const Duration(milliseconds: 60))
          .then((_) => _spring());
    } else {
      _spring();
    }
  }

  void _spring() {
    if (!mounted) return;
    _c.animateTo(
      0,
      duration: const Duration(milliseconds: 450),
      curve: const ElasticOutCurve(0.6),
    );
  }

  Widget _scaled(double pressedScale, Widget child) => AnimatedBuilder(
    animation: _c,
    child: child,
    builder: (_, child) =>
        Transform.scale(scale: 1 - _c.value * (1 - pressedScale), child: child),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }
}

/// 누르면 살짝 눌리는 탭 반응.
/// 카드·버튼·타일을 감싸서 쓴다. [onTap] 이 null 이면 반응하지 않는다.
class Bouncy extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool haptic;

  const Bouncy({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.95,
    this.haptic = true,
  });

  @override
  State<Bouncy> createState() => _BouncyState();
}

class _BouncyState extends State<Bouncy>
    with SingleTickerProviderStateMixin, _Springy {
  @override
  Widget build(BuildContext context) {
    // 화면 낭독기가 '버튼'으로 읽도록 알려 준다.
    return Semantics(
      button: widget.onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => _press(),
        onTapUp: widget.onTap == null ? null : (_) => _release(),
        onTapCancel: widget.onTap == null ? null : _release,
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) HapticFeedback.selectionClick();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress,
        child: _scaled(widget.pressedScale, widget.child),
      ),
    );
  }
}

/// 목록 항목 감싸개. 새 디자인에서는 등장 효과를 쓰지 않는다.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;

  const FadeSlideIn({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) => child;
}

/// 리스트 children 을 순서대로 FadeSlideIn 으로 감싼다.
List<Widget> staggered(List<Widget> children) => [
  for (var i = 0; i < children.length; i++)
    FadeSlideIn(index: i, child: children[i]),
];

/// 값이 바뀌는 자리. 새 디자인에서는 튀는 효과를 쓰지 않는다.
class PopOnChange extends StatelessWidget {
  final Object? value;
  final Widget child;
  const PopOnChange({super.key, required this.value, required this.child});

  @override
  Widget build(BuildContext context) => child;
}

/// 자식의 탭 처리와 경쟁하지 않고(Listener) 누르는 동안만 살짝 작아지는 반응.
class PressScale extends StatefulWidget {
  final Widget child;
  final double pressedScale;
  const PressScale({super.key, required this.child, this.pressedScale = 0.94});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale>
    with SingleTickerProviderStateMixin, _Springy {
  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {
        if (_enabled) _press();
      },
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: _scaled(widget.pressedScale, widget.child),
    );
  }

  /// 꺼진 버튼은 반응하지 않는다.
  bool get _enabled => switch (widget.child) {
    ButtonStyleButton b => b.enabled,
    IconButton b => b.onPressed != null,
    FloatingActionButton b => b.onPressed != null,
    _ => true,
  };
}

/// 하트 자리. 새 디자인에서는 박동 효과를 쓰지 않는다.
class Heartbeat extends StatelessWidget {
  final Widget child;
  const Heartbeat({super.key, required this.child});

  @override
  Widget build(BuildContext context) => child;
}
