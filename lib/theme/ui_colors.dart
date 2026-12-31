import 'package:flutter/material.dart';

/// 색 바탕 하나와 그 위의 글자색.
class UiField {
  const UiField(this.color, this.text);

  final Color color;
  final Color text;
}

/// 앱 전체의 색(2026-12-31 사용자가 고른 "위젯" 메인에 맞춤). 흰 바탕에 테두리 없는
/// 둥근 칸을 놓고, 가장 중요한 칸 하나만 노랑이나 남보라로 칠한다. 버튼과 고른 항목은
/// 검정이다. 사용자 요청으로 파스텔톤은 쓰지 않는다. 단추·입력칸처럼 자잘한 색은
/// [AppColors]에 있다.
abstract final class UiColors {
  /// 탭 화면의 바탕.
  static const Color page = Color(0xFFFFFFFF);

  /// 눌러서 들어간 화면의 바탕. 카드는 테두리로 구분한다.
  static const Color background = Color(0xFFFFFFFF);

  /// 칸(카드)의 바탕. 테두리 없이 이 색으로만 구분한다.
  static const Color card = Color(0xFFF0F1F5);

  /// 칸 위에서도 보이는 작은 회색 칸.
  static const Color chip = Color(0xFFE3E5EB);

  /// 구분선, 시간표 가로줄.
  static const Color line = Color(0xFFE3E5EB);

  /// 입력칸의 테두리.
  static const Color outline = Color(0xFFE1E4EA);

  /// 제목·본문 글자.
  static const Color ink = Color(0xFF17150C);

  /// 제목 아래 설명처럼 한 단계 옅은 글자.
  static const Color sub = Color(0xFF5E5F67);

  /// 강조색(남보라). 버튼은 [ink]로 칠한다.
  static const Color blue = Color(0xFF4A3BFF);

  /// 흰 바탕 위의 강조 글자.
  static const Color blueText = Color(0xFF3D2EE0);

  /// 흰 바탕 위의 주황 글자.
  static const Color orangeText = Color(0xFFC93C08);

  /// 고른 항목의 바탕.
  static const Color blueSoft = Color(0xFFE3E5EB);

  /// 지금 시각, 새 글 점.
  static const Color red = Color(0xFFE5254E);

  /// 가까운 마감 표시의 글자와 바탕.
  static const Color dueText = Color(0xFFFFFFFF);
  static const Color dueSoft = Color(0xFFD91E4A);

  /// 달력의 일요일.
  static const Color sunday = Color(0xFFD01645);

  /// 선택되지 않은 탭.
  static const Color navOff = Color(0xFF74757E);

  // 화면과 항목에 칠하는 색.
  static const _white = Color(0xFFFFFFFF);
  static const UiField indigo = UiField(blue, _white);
  static const UiField yellow = UiField(Color(0xFFFFCD0A), ink);
  static const UiField orange = UiField(Color(0xFFFF6A1A), ink);
  static const UiField pinkRed = UiField(Color(0xFFD91E4A), _white);
  static const UiField dark = UiField(ink, _white);

  /// 화면마다 하나씩 두는 노란 큰 칸의 바탕.
  static const Gradient yellowGradient = RadialGradient(
    center: Alignment(0.76, 0.56),
    radius: 1,
    colors: [Color(0xFFFFE566), Color(0xFFFFCD0A)],
    stops: [0, 0.75],
  );

  /// 남보라 칸의 바탕.
  static const Gradient indigoGradient = LinearGradient(
    begin: Alignment(-0.5, -1),
    end: Alignment(0.5, 1),
    colors: [Color(0xFF4A3BFF), Color(0xFF2A1FC9)],
  );
}
