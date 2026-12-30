import 'package:flutter/material.dart';

import 'confirm_dialog.dart';

/// 작성 중인 내용이 있으면 뒤로가기 전에 한 번 물어본다.
///
/// [watch] 에 넣은 컨트롤러가 바뀌면 [isDirty] 를 다시 확인한다. 날짜·기분처럼
/// `setState` 로 바뀌는 값은 부모가 다시 그려지면서 반영된다.
/// 저장에 성공한 뒤의 `Navigator.pop` 은 막지 않는다.
class UnsavedGuard extends StatelessWidget {
  final bool Function() isDirty;
  final List<Listenable> watch;
  final Widget child;

  const UnsavedGuard({
    super.key,
    required this.isDirty,
    required this.child,
    this.watch = const [],
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(watch),
      builder: (context, child) => PopScope(
        canPop: !isDirty(),
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final navigator = Navigator.of(context);
          final leave = await showConfirmDialog(
            context,
            title: '작성을 그만둘까요?',
            message: '지금 나가면 작성한 내용이 사라져요.',
            cancelLabel: '계속 쓰기',
            confirmLabel: '나가기',
            destructive: true,
          );
          if (leave && navigator.mounted) navigator.pop();
        },
        child: child!,
      ),
      child: child,
    );
  }
}
