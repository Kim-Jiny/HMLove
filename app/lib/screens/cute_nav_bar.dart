import 'package:flutter/material.dart';

import '../widgets/common/content_frame.dart';
import '../core/theme.dart';
import '../widgets/cute/motion.dart';
import '../core/design_tokens.dart';

/// 하단 바 한 칸.
class NavEntry {
  final int branch;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final int badge;

  const NavEntry({
    required this.branch,
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.badge = 0,
  });
}

/// 하단 바. [entries] 를 같은 폭으로 놓고, [onAdd] 가 있으면 가운데에 더하기를 둔다.
class CuteNavBar extends StatelessWidget {
  final List<NavEntry> entries;
  final int selectedBranch;
  final ValueChanged<int> onSelect;
  final VoidCallback? onAdd;

  const CuteNavBar({
    super.key,
    required this.entries,
    required this.selectedBranch,
    required this.onSelect,
    this.onAdd,
  });

  static const _barHeight = 62.0;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final items = <Widget>[
      for (final e in entries)
        Expanded(
          child: _NavItem(
            entry: e,
            selected: e.branch == selectedBranch,
            onTap: () => onSelect(e.branch),
          ),
        ),
    ];
    if (onAdd != null) {
      items.insert(
        (items.length / 2).ceil(),
        Expanded(child: _AddButton(onAdd!)),
      );
    }
    return Container(
      // 큰 글씨에서도 라벨이 잘리지 않게 높이는 최소값만 준다.
      constraints: BoxConstraints(minHeight: _barHeight + bottom),
      padding: EdgeInsets.only(top: AppSpace.sm, bottom: bottom + AppSpace.sm),
      decoration: BoxDecoration(
        color: AppTheme.backgroundColor,
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
      ),
      // 넓은 화면에서는 칸이 벌어지지 않게 가운데에 모은다.
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: WideLayout.content),
          child: Row(children: items),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AddButton(this.onTap);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '새로 남기기',
      child: Bouncy(
        onTap: onTap,
        child: Center(
          heightFactor: 1,
          child: Container(
            width: 52,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.textPrimary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.add, color: AppTheme.backgroundColor, size: 24),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final NavEntry entry;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.textPrimary : AppTheme.textSecondary;
    final icon = Icon(
      selected ? entry.activeIcon : entry.icon,
      size: 24,
      color: color,
    );
    return Semantics(
      selected: selected,
      child: Bouncy(
        onTap: onTap,
        haptic: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            entry.badge > 0
                ? Badge(
                    label: Text(
                      entry.badge > 99 ? '99+' : '${entry.badge}',
                      style: TextStyle(
                        fontSize: AppType.caption,
                        color: AppTheme.onPrimary,
                      ),
                    ),
                    backgroundColor: AppTheme.youColor,
                    child: icon,
                  )
                : icon,
            const SizedBox(height: AppSpace.xs),
            Text(
              entry.label,
              style: TextStyle(
                fontSize: AppType.caption,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
