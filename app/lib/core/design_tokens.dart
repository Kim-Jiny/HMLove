// 화면 규격. 글자 크기와 여백은 여기 있는 값만 쓴다.

/// 여백. 화면 좌우는 [page].
abstract final class AppSpace {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// 화면 좌우 여백.
  static const double page = 20;
}

/// 글자 크기. 글꼴은 테마에서 Pretendard 로 정한다.
abstract final class AppType {
  /// 시각, 보조 설명
  static const double caption = 12;

  /// 본문 보조, 목록 설명
  static const double sub = 14;

  /// 본문, 버튼
  static const double body = 16;

  /// 소제목, 대화상자 제목
  static const double title = 18;

  /// 화면 제목
  static const double heading = 20;

  /// 큰 안내 문구
  static const double display = 28;

  /// 함께한 날 같은 숫자 하나
  static const double hero = 40;
}
