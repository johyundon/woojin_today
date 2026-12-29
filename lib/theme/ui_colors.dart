import 'package:flutter/material.dart';

/// 카드형 디자인(2026-12-29 사용자가 고른 시안 9)의 색. 옅은 회색 바탕에 흰
/// 카드를 놓고, 눌러야 할 것과 오늘에만 파랑을 쓴다. 단추·입력칸처럼 자잘한 색은
/// [AppColors]에 있다.
abstract final class UiColors {
  /// 화면 바탕.
  static const Color background = Color(0xFFF3F4F6);

  /// 카드 바탕.
  static const Color card = Color(0xFFFFFFFF);

  /// 카드 안의 구분선과 탭 바 윗줄, 시간표 가로줄.
  static const Color line = Color(0xFFECEEF1);

  /// 제목·본문 글자.
  static const Color ink = Color(0xFF17191C);

  /// 제목 아래 설명처럼 한 단계 옅은 글자.
  static const Color sub = Color(0xFF5F6672);

  /// 버튼, 오늘, 선택된 탭.
  static const Color blue = Color(0xFF0A78E6);

  /// 흰 바탕과 회색 바탕 위의 파란 글자. 작아도 읽히게 [blue]보다 조금 진하다.
  static const Color blueText = Color(0xFF0A66C8);

  /// 파란 글자를 얹는 옅은 바탕.
  static const Color blueSoft = Color(0xFFEAF1FD);

  /// 지금 시각, 새 글 점.
  static const Color red = Color(0xFFE03131);

  /// 가까운 마감 표시의 글자와 바탕.
  static const Color dueText = Color(0xFFB42323);
  static const Color dueSoft = Color(0xFFFDEBEB);

  /// 달력의 일요일.
  static const Color sunday = Color(0xFFD12B2B);

  /// 선택되지 않은 탭.
  static const Color navOff = Color(0xFF6B727D);
}
