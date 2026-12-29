import 'package:flutter/material.dart';

/// 나 / 상대 / 함께, 세 색 한 벌.
class PairColors {
  final Color me;
  final Color you;
  final Color us;
  const PairColors(this.me, this.you, this.us);
}

/// 사용자가 고를 수 있는 색 조합. [id] 는 저장값이라 바꾸지 않는다.
class AppPalette {
  final String id;
  final String name;
  final PairColors light;
  final PairColors dark;

  const AppPalette(this.id, this.name, this.light, this.dark);

  static const all = <AppPalette>[
    AppPalette(
      'blue_coral',
      '블루와 코랄',
      PairColors(Color(0xFF3D5FD9), Color(0xFFD93F5C), Color(0xFF7B4DB0)),
      PairColors(Color(0xFF7C97FF), Color(0xFFFF7F95), Color(0xFFB58BE8)),
    ),
    AppPalette(
      'teal_apricot',
      '청록과 살구',
      PairColors(Color(0xFF0E7C71), Color(0xFFC4571F), Color(0xFF7A6A2E)),
      PairColors(Color(0xFF3FC0B1), Color(0xFFFF9A6B), Color(0xFFC9B45C)),
    ),
    AppPalette(
      'ink_rose',
      '먹색과 로즈',
      PairColors(Color(0xFF34333D), Color(0xFFCC3A69), Color(0xFF8E3C6A)),
      PairColors(Color(0xFFC9C7D6), Color(0xFFFF77A2), Color(0xFFE08AB8)),
    ),
    AppPalette(
      'violet_green',
      '보라와 초록',
      PairColors(Color(0xFF6A4FD0), Color(0xFF167A5C), Color(0xFF2E6F9E)),
      PairColors(Color(0xFFA993FF), Color(0xFF4FD1A8), Color(0xFF74B7E8)),
    ),
    AppPalette(
      'plum_amber',
      '자두와 호박',
      PairColors(Color(0xFFB8356B), Color(0xFFA8620F), Color(0xFF9A4A3C)),
      PairColors(Color(0xFFF27BAA), Color(0xFFF2AC52), Color(0xFFE8907C)),
    ),
  ];

  static AppPalette byId(String? id) =>
      all.firstWhere((p) => p.id == id, orElse: () => all.first);
}
