import 'package:flutter/material.dart';

/// 색 바탕 하나와 그 위의 글자색, 아래쪽 두께에 칠하는 진한 색.
class UiField {
  const UiField(this.color, this.text, this.edge);

  final Color color;
  final Color text;

  /// 버튼과 칸 아래쪽에 두께처럼 보이는 색.
  final Color edge;
}

/// "오늘 길잡이" 디자인(2026-12-29 사용자가 고른 시안)의 색. 흰 바탕에 선명한 색을
/// 쓰고, 버튼과 칸은 아래쪽을 진하게 칠해 도톰해 보이게 한다. 사용자 요청으로
/// 파스텔톤은 쓰지 않는다. 단추·입력칸처럼 자잘한 색은 [AppColors]에 있다.
abstract final class UiColors {
  /// 탭 화면의 바탕.
  static const Color page = Color(0xFFFFFFFF);

  /// 눌러서 들어간 화면의 바탕. 카드는 테두리로 구분한다.
  static const Color background = Color(0xFFFFFFFF);

  /// 카드 바탕.
  static const Color card = Color(0xFFFFFFFF);

  /// 흰 바탕 위의 작은 회색 칸.
  static const Color chip = Color(0xFFEFF1F4);

  /// 구분선, 시간표 가로줄.
  static const Color line = Color(0xFFE9EBEF);

  /// 카드와 안 고른 버튼의 테두리.
  static const Color outline = Color(0xFFE1E4EA);

  /// 제목·본문 글자.
  static const Color ink = Color(0xFF16181D);

  /// 제목 아래 설명처럼 한 단계 옅은 글자.
  static const Color sub = Color(0xFF5F6571);

  /// 버튼, 지금 할 일.
  static const Color blue = Color(0xFF1463FF);

  /// 흰 바탕 위의 파란 글자.
  static const Color blueText = Color(0xFF1159E8);

  /// 흰 바탕 위의 주황 글자.
  static const Color orangeText = Color(0xFFC93C08);

  /// 고른 항목의 바탕.
  static const Color blueSoft = Color(0xFFEFF1F4);

  /// 지금 시각, 새 글 점.
  static const Color red = Color(0xFFE5254E);

  /// 가까운 마감 표시의 글자와 바탕.
  static const Color dueText = Color(0xFFFFFFFF);
  static const Color dueSoft = Color(0xFFD91E4A);

  /// 달력의 일요일.
  static const Color sunday = Color(0xFFD01645);

  /// 선택되지 않은 탭.
  static const Color navOff = Color(0xFF747B87);

  // 화면과 항목에 칠하는 색.
  static const _white = Color(0xFFFFFFFF);
  static const UiField fieldBlue = UiField(blue, _white, Color(0xFF0A45C2));
  static const UiField yellow = UiField(
    Color(0xFFFFB700),
    ink,
    Color(0xFFD99300),
  );
  static const UiField orange = UiField(
    Color(0xFFFF5A1F),
    ink,
    Color(0xFFC93C08),
  );
  static const UiField purple = UiField(
    Color(0xFF7A3FF2),
    _white,
    Color(0xFF5722BD),
  );
  static const UiField pinkRed = UiField(
    Color(0xFFD91E4A),
    _white,
    Color(0xFFA30F32),
  );
  static const UiField dark = UiField(ink, _white, Color(0xFF000000));
}
