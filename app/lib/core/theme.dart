import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_palette.dart';
import 'design_tokens.dart';

export 'app_palette.dart';

/// 두 사람의 색 디자인 시스템.
///
/// 나(me)와 상대(you)가 색을 하나씩 갖고, 둘이 함께인 것은 섞인 색(us)을 쓴다.
/// 색은 사용자가 고른 [palette] 와 밝기([isDark])에 따라 달라지므로 모두
/// getter 다. 화면에서 `Color(0x...)` 나 `Colors.white` 를 직접 쓰지 않는다.
class AppTheme {
  AppTheme._();

  static const String fontFamily = 'Pretendard';

  /// 현재 색 조합과 밝기. 바꾸는 곳은 앱 루트 한 곳뿐이다.
  static AppPalette palette = AppPalette.all.first;
  static bool isDark = false;

  static PairColors get _pair => isDark ? palette.dark : palette.light;

  static Color _soft(Color c) => Color.alphaBlend(
    c.withValues(alpha: isDark ? 0.18 : 0.11),
    backgroundColor,
  );

  // 사람의 색
  static Color get primaryColor => _pair.me;
  static Color get youColor => _pair.you;
  static Color get usColor => _pair.us;
  static Color get primarySoft => _soft(primaryColor);
  static Color get youSoft => _soft(youColor);
  static Color get usSoft => _soft(usColor);
  static Color get primaryLight =>
      Color.alphaBlend(primaryColor.withValues(alpha: 0.45), backgroundColor);
  static Color get primaryDark => Color.lerp(primaryColor, textPrimary, 0.25)!;
  static Color get accentColor => youColor;

  /// 색 면 위에 올리는 글자·아이콘 색.
  static Color get onPrimary => isDark ? const Color(0xFF17161B) : Colors.white;

  // 예전 카테고리 색 이름 → 사람의 색
  static Color get lavender => usColor;
  static Color get lavenderSoft => usSoft;
  static Color get mint => primaryColor;
  static Color get mintSoft => primarySoft;
  static Color get sky => primaryColor;
  static Color get skySoft => primarySoft;
  static Color get peach => youColor;
  static Color get peachSoft => youSoft;
  static Color get butter =>
      isDark ? const Color(0xFFE2BE5C) : const Color(0xFFB8860B);
  static Color get butterSoft => _soft(butter);

  // 바탕
  static Color get backgroundColor =>
      isDark ? const Color(0xFF17161B) : Colors.white;
  static Color get surfaceColor => backgroundColor;

  /// 카드·입력칸처럼 바탕에서 한 단 들어간 면.
  static Color get cardColor =>
      isDark ? const Color(0xFF232229) : const Color(0xFFF3F3F6);
  static Color get borderColor =>
      isDark ? const Color(0xFF2E2D36) : const Color(0xFFE8E7ED);
  static Color get softOutline => borderColor;
  static Color get paperColor => primarySoft;

  /// 선택 표시처럼 가장 진하게 강조할 때. 글자색과 같다.
  static Color get ink => textPrimary;

  // 글자
  static Color get textPrimary =>
      isDark ? const Color(0xFFF3F2F6) : const Color(0xFF18171D);
  static Color get textSecondary =>
      isDark ? const Color(0xFFA3A1AD) : const Color(0xFF6D6B76);
  static Color get textHint =>
      isDark ? const Color(0xFF85838F) : const Color(0xFF8B8994);

  // 상태
  static Color get errorColor =>
      isDark ? const Color(0xFFFF6B70) : const Color(0xFFD93A40);
  static Color get successColor =>
      isDark ? const Color(0xFF5DCB94) : const Color(0xFF2E9E6B);
  static Color get warningColor =>
      isDark ? const Color(0xFFF5C35A) : const Color(0xFFC98A0B);

  /// 게임 칸처럼 서로 구분돼야 하는 색. 흰 글자를 올릴 수 있는 진하기이며
  /// 고른 색 조합과 무관하다.
  static const List<Color> series = [
    Color(0xFF3D5FD9),
    Color(0xFFD93F5C),
    Color(0xFF167A5C),
    Color(0xFFA8620F),
    Color(0xFF7B4DB0),
    Color(0xFF0E7490),
    Color(0xFFB8356B),
    Color(0xFF55534F),
  ];

  // Radius - 새 화면은 이 값만 쓴다(8·12·16·20·24).
  static const double radiusXs = 8;
  static const double radiusSm = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 24;

  static LinearGradient get primaryGradient =>
      LinearGradient(colors: [primaryColor, primaryColor]);

  static LinearGradient get heroGradient =>
      LinearGradient(colors: [backgroundColor, backgroundColor]);

  /// 윤곽선 굵기. 구분이 필요한 곳의 얇은 선에만 쓴다.
  static const double outlineWidth = 1;

  /// 윤곽선 없는 면 카드.
  static BoxDecoration cardDecoration({Color? color}) => BoxDecoration(
    color: color ?? cardColor,
    borderRadius: BorderRadius.circular(radiusMd),
  );

  static SystemUiOverlayStyle get overlayStyle => SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: backgroundColor,
    systemNavigationBarIconBrightness: isDark
        ? Brightness.light
        : Brightness.dark,
  );

  static ThemeData get theme {
    final brightness = isDark ? Brightness.dark : Brightness.light;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primaryColor,
          brightness: brightness,
        ).copyWith(
          primary: primaryColor,
          onPrimary: onPrimary,
          primaryContainer: primarySoft,
          onPrimaryContainer: primaryDark,
          secondary: accentColor,
          secondaryContainer: lavenderSoft,
          surface: surfaceColor,
          surfaceTint: Colors.transparent,
          onSurface: textPrimary,
          outline: borderColor,
          outlineVariant: borderColor,
          error: errorColor,
        );

    final roundedShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusSm),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: backgroundColor,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: backgroundColor,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: overlayStyle,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: textPrimary,
          fontSize: AppType.heading,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: backgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: primarySoft,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected ? primaryColor : textSecondary,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: AppType.caption,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? primaryColor : textSecondary,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd + 4),
        ),
        margin: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.sm,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: onPrimary,
          disabledBackgroundColor: primaryLight.withValues(alpha: 0.5),
          disabledForegroundColor: onPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.xxxl,
            vertical: AppSpace.lg,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: AppType.body,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: BorderSide(color: borderColor),
          backgroundColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.xxxl,
            vertical: AppSpace.lg,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: AppType.body,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryColor,
          shape: roundedShape,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.lg,
        ),
        border: _inputBorder(Colors.transparent),
        enabledBorder: _inputBorder(Colors.transparent),
        focusedBorder: _inputBorder(primaryColor, width: 1.5),
        errorBorder: _inputBorder(errorColor),
        focusedErrorBorder: _inputBorder(errorColor, width: 1.5),
        hintStyle: TextStyle(color: textHint, fontSize: AppType.sub),
        labelStyle: TextStyle(color: textSecondary, fontSize: AppType.sub),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primaryColor,
        foregroundColor: onPrimary,
        elevation: 2,
        highlightElevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd + 4),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: backgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
        ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: AppType.title,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: AppType.sub,
          height: 1.5,
          color: textSecondary,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: backgroundColor,
        surfaceTintColor: Colors.transparent,
        showDragHandle: false,
        dragHandleColor: borderColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: textPrimary,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: backgroundColor,
          fontSize: AppType.sub,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: primarySoft,
          selectedForegroundColor: textPrimary,
          foregroundColor: textSecondary,
          side: BorderSide(color: borderColor),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: primarySoft,
        selectedColor: primaryColor,
        side: BorderSide.none,
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: AppType.sub,
          fontWeight: FontWeight.w500,
          color: textPrimary,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(
          isDark ? textPrimary : Colors.white,
        ),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? primaryColor
              : borderColor;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: textSecondary,
        contentPadding: EdgeInsets.symmetric(horizontal: AppSpace.lg),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primaryColor,
        linearTrackColor: primarySoft,
      ),
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          fontSize: AppType.display,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.5,
        ),
        headlineMedium: TextStyle(
          fontSize: AppType.display,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.4,
        ),
        headlineSmall: TextStyle(
          fontSize: AppType.heading,
          fontWeight: FontWeight.w600,
          color: textPrimary,
          letterSpacing: -0.3,
        ),
        titleLarge: TextStyle(
          fontSize: AppType.title,
          fontWeight: FontWeight.w600,
          color: textPrimary,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          fontSize: AppType.body,
          fontWeight: FontWeight.w500,
          color: textPrimary,
        ),
        titleSmall: TextStyle(
          fontSize: AppType.sub,
          fontWeight: FontWeight.w500,
          color: textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: AppType.body,
          height: 1.5,
          color: textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: AppType.sub,
          height: 1.5,
          color: textPrimary,
        ),
        bodySmall: TextStyle(
          fontSize: AppType.caption,
          height: 1.4,
          color: textSecondary,
        ),
        labelLarge: TextStyle(
          fontSize: AppType.sub,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusMd),
        borderSide: BorderSide(color: color, width: width),
      );
}
