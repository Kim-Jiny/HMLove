import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../core/app_palette.dart';
import '../core/constants.dart';

/// 화면 색 설정. 이 기기에만 저장한다.
class Appearance {
  final AppPalette palette;
  final ThemeMode mode;
  const Appearance(this.palette, this.mode);

  bool isDark(Brightness platform) => switch (mode) {
    ThemeMode.light => false,
    ThemeMode.dark => true,
    ThemeMode.system => platform == Brightness.dark,
  };
}

class AppearanceNotifier extends Notifier<Appearance> {
  static const _paletteKey = 'palette';
  static const _modeKey = 'themeMode';

  Box? get _box => Hive.isBoxOpen(AppConstants.settingsBox)
      ? Hive.box(AppConstants.settingsBox)
      : null;

  @override
  Appearance build() {
    final mode = _box?.get(_modeKey);
    return Appearance(
      AppPalette.byId(_box?.get(_paletteKey) as String?),
      ThemeMode.values.firstWhere(
        (m) => m.name == mode,
        orElse: () => ThemeMode.system,
      ),
    );
  }

  void setPalette(AppPalette palette) {
    _box?.put(_paletteKey, palette.id);
    state = Appearance(palette, state.mode);
  }

  void setMode(ThemeMode mode) {
    _box?.put(_modeKey, mode.name);
    state = Appearance(state.palette, mode);
  }
}

final appearanceProvider = NotifierProvider<AppearanceNotifier, Appearance>(
  AppearanceNotifier.new,
);
