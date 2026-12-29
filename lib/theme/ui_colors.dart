import 'package:flutter/material.dart';

/// 색 바탕 하나와 그 위의 글자색.
class UiField {
  const UiField(this.color, this.text);

  final Color color;
  final Color text;
}

/// "또렷한 색" 디자인(2026-12-29 사용자가 고른 시안 1-1)의 색. 흰 바탕에 화면마다
/// 색 하나를 크게 칠해, 지금 무엇을 할 차례인지 색으로 알 수 있게 한다.
/// 단추·입력칸처럼 자잘한 색은 [AppColors]에 있다.
abstract final class UiColors {
  /// 탭 화면의 바탕.
  static const Color page = Color(0xFFFFFFFF);

  /// 흰 카드를 놓는 안쪽 화면의 바탕.
  static const Color background = Color(0xFFF4F6FA);

  /// 카드 바탕.
  static const Color card = Color(0xFFFFFFFF);

  /// 흰 바탕 위의 옅은 단추·칩.
  static const Color chip = Color(0xFFF1F3F6);

  /// 구분선, 시간표 가로줄.
  static const Color line = Color(0xFFECEEF2);

  /// 제목·본문 글자. 고른 날짜와 진한 버튼 바탕에도 쓴다.
  static const Color ink = Color(0xFF15181E);

  /// 제목 아래 설명처럼 한 단계 옅은 글자.
  static const Color sub = Color(0xFF5A616D);

  /// 버튼, 수업.
  static const Color blue = Color(0xFF1E6FF2);

  /// 흰 바탕 위의 파란 글자.
  static const Color blueText = Color(0xFF1261DB);

  /// 파란 글자를 얹는 옅은 바탕.
  static const Color blueSoft = Color(0xFFE4EEFF);

  /// 지금 시각, 새 글 점.
  static const Color red = Color(0xFFE5383B);

  /// 가까운 마감 표시의 글자와 바탕.
  static const Color dueText = Color(0xFF8A2412);
  static const Color dueSoft = Color(0xFFFFDCD3);

  /// 달력의 일요일.
  static const Color sunday = Color(0xFFD12B2B);

  /// 선택되지 않은 탭.
  static const Color navOff = Color(0xFF656C78);

  // 화면과 항목에 칠하는 색.
  static const UiField fieldBlue = UiField(blue, Color(0xFFFFFFFF));
  static const UiField sky = UiField(Color(0xFFD3E6FF), Color(0xFF0B3E8F));
  static const UiField lemon = UiField(Color(0xFFFFD53D), Color(0xFF3B2C00));
  static const UiField butter = UiField(Color(0xFFFFEFB3), Color(0xFF5B4300));
  static const UiField coral = UiField(Color(0xFFFF7D66), Color(0xFF3D0B02));
  static const UiField peach = UiField(Color(0xFFFFDCD3), Color(0xFF8A2412));
  static const UiField lilac = UiField(Color(0xFFC6B5FF), Color(0xFF25105F));
  static const UiField lavender = UiField(Color(0xFFE8E0FF), Color(0xFF46309A));
  static const UiField aqua = UiField(Color(0xFFCDF1F5), Color(0xFF0A4C57));
  static const UiField pink = UiField(Color(0xFFFFD9E8), Color(0xFF86204F));
}
