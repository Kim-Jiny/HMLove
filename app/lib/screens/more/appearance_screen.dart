import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../providers/appearance_provider.dart';
import '../../core/design_tokens.dart';

/// 두 사람의 색과 밝기를 고른다.
class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  static const _modes = {
    ThemeMode.system: '기기 설정',
    ThemeMode.light: '밝게',
    ThemeMode.dark: '어둡게',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);
    final notifier = ref.read(appearanceProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('화면과 색')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.xl,
          AppSpace.sm,
          AppSpace.xl,
          AppSpace.xxxl,
        ),
        children: [
          Text(
            '앞의 색이 나, 뒤의 색이 상대예요. 이 기기에만 적용돼요.',
            style: TextStyle(
              fontSize: AppType.sub,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          for (final p in AppPalette.all)
            _PaletteTile(
              palette: p,
              selected: p.id == appearance.palette.id,
              onTap: () => notifier.setPalette(p),
            ),
          const SizedBox(height: AppSpace.lg),
          Text(
            '화면 모드',
            style: TextStyle(
              fontSize: AppType.sub,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              for (final m in _modes.entries)
                ButtonSegment(value: m.key, label: Text(m.value)),
            ],
            selected: {appearance.mode},
            onSelectionChanged: (v) => notifier.setMode(v.first),
          ),
        ],
      ),
    );
  }
}

class _PaletteTile extends StatelessWidget {
  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  const _PaletteTile({
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pair = AppTheme.isDark ? palette.dark : palette.light;
    Widget dot(Color c) => Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: AppTheme.cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            side: BorderSide(
              color: selected ? AppTheme.textPrimary : Colors.transparent,
              width: 2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.lg),
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    height: 28,
                    child: Stack(
                      children: [
                        dot(pair.me),
                        Positioned(left: 20, child: dot(pair.you)),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.lg),
                  Expanded(
                    child: Text(
                      palette.name,
                      style: TextStyle(
                        fontSize: AppType.body,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  if (selected) Icon(Icons.check, color: AppTheme.textPrimary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
