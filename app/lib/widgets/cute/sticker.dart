import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/wish_item.dart';

/// 위시리스트 카테고리 등에 쓰는 작은 스티커 일러스트 (이모지 대체).
enum StickerKind { pin, food, target, sparkle, heart, gift }

class Sticker extends StatelessWidget {
  final StickerKind kind;
  final double size;
  const Sticker(this.kind, {super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (kind) {
      StickerKind.pin => (Icons.place_outlined, AppTheme.usColor),
      StickerKind.food => (Icons.restaurant_outlined, AppTheme.youColor),
      StickerKind.target => (Icons.flag_outlined, AppTheme.primaryColor),
      StickerKind.sparkle => (Icons.auto_awesome_outlined, AppTheme.usColor),
      StickerKind.heart => (Icons.favorite_border, AppTheme.youColor),
      StickerKind.gift => (Icons.mail_outline, AppTheme.usColor),
    };
    return Icon(icon, size: size, color: color);
  }
}

/// 위시리스트 카테고리 → 스티커.
StickerKind stickerFor(WishCategory c) => switch (c) {
  WishCategory.PLACE => StickerKind.pin,
  WishCategory.FOOD => StickerKind.food,
  WishCategory.ACTIVITY => StickerKind.target,
  WishCategory.OTHER => StickerKind.sparkle,
};
