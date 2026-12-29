import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../widgets/common/content_frame.dart';
import '../core/theme.dart';
import '../models/diary_entry.dart';
import '../providers/compose_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/common/sheet_handle.dart';
import '../widgets/common/sheet_row.dart';
import 'diary/diary_write_screen.dart';
import '../core/design_tokens.dart';

/// 가운데 더하기: 모든 작성의 시작점. [goBranch] 는 탭을 옮긴다.
Future<void> showAddSheet(
  BuildContext context,
  WidgetRef ref, {
  required ValueChanged<int> goBranch,
}) async {
  final isSolo = ref.read(isSoloProvider);
  final router = GoRouter.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);

  void diary(DiaryKind kind) => navigator.push(
    MaterialPageRoute(
      builder: (_) => ContentFrame(child: DiaryWriteScreen(kind: kind)),
    ),
  );

  final options = <(IconData, String, String?, VoidCallback)>[
    (
      Icons.image_outlined,
      '사진이나 글',
      null,
      () {
        ref.read(composeProvider.notifier).request(ComposeRequest.post);
        goBranch(3);
      },
    ),
    (
      Icons.menu_book_outlined,
      '교환일기',
      '둘이 같이 봐요',
      () => diary(DiaryKind.shared),
    ),
    (Icons.lock_outline, '나만 보는 일기', null, () => diary(DiaryKind.private)),
    (
      Icons.mail_outline,
      '편지',
      '원하는 날짜에 도착해요',
      () => router.push('/letter/write'),
    ),
    if (!isSolo)
      (
        Icons.brush_outlined,
        '손그림',
        null,
        () {
          router.go('/doodle');
          router.push('/doodle/canvas');
        },
      ),
    (
      Icons.event_outlined,
      '일정',
      null,
      () {
        ref.read(composeProvider.notifier).request(ComposeRequest.event);
        goBranch(2);
      },
    ),
    (Icons.favorite_border, '위시', null, () => router.push('/wishlist')),
  ];

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpace.xl,
            AppSpace.md,
            AppSpace.xl,
            AppSpace.md,
          ),
          children: [
            const Center(child: SheetHandle()),
            const SizedBox(height: AppSpace.md),
            Text(
              '무엇을 남길까요?',
              style: TextStyle(
                fontSize: AppType.title,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            for (final (icon, title, subtitle, action) in options)
              SheetRow(
                icon: icon,
                title: title,
                subtitle: subtitle,
                onTap: () {
                  Navigator.pop(sheetContext);
                  action();
                },
              ),
          ],
        ),
      ),
    ),
  );
}
