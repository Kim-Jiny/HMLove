import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/design_tokens.dart';

/// 목록 한 줄: [아이콘 면] 제목 / 설명 ... 오른쪽 행동. 카드 없이 면 아이콘만 둔다.
class SheetRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? action;
  final Color? color;
  final Color? background;
  final VoidCallback? onTap;

  const SheetRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    this.color,
    this.background,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: background ?? AppTheme.cardColor,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: Icon(
                  icon,
                  size: 22,
                  color: color ?? AppTheme.textPrimary,
                ),
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppType.body,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: AppType.caption,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              if (action != null) ...[
                const SizedBox(width: AppSpace.md),
                Text(
                  action!,
                  style: TextStyle(
                    fontSize: AppType.sub,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.usColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
