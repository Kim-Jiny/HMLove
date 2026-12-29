import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../cute/motion.dart';

/// 앱 공통 확인창. 확인을 누르면 true, 취소·바깥 터치면 false.
/// [destructive] 면 확인 버튼을 빨갛게 칠한다(삭제·해제 등).
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = '확인',
  String cancelLabel = '취소',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        PressScale(
          child: TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.textSecondary,
            ),
            child: Text(cancelLabel),
          ),
        ),
        PressScale(
          child: TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: destructive
                ? TextButton.styleFrom(foregroundColor: AppTheme.errorColor)
                : null,
            child: Text(confirmLabel),
          ),
        ),
      ],
    ),
  );
  return result ?? false;
}
