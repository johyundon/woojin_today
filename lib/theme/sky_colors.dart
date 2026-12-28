import 'package:flutter/material.dart';

/// "맑은 하늘" 디자인(2026-12-28 사용자가 고른 시안 3)의 색. 하늘 배경과
/// 그 위의 카드에 쓴다. 단추·입력칸처럼 자잘한 색은 [AppColors]에 있다.
abstract final class SkyColors {
  /// 제목·본문의 남색 글자.
  static const Color navy = Color(0xFF12315E);

  /// 제목 아래 설명처럼 한 단계 옅은 글자.
  static const Color sub = Color(0xFF36507A);

  /// 버튼, 오늘, 선택된 탭.
  static const Color blue = Color(0xFF0E5FC2);

  /// 마감과 지금 시각.
  static const Color red = Color(0xFFC2273F);

  /// 달력의 일요일.
  static const Color sunday = Color(0xFFA81C35);

  /// 선택되지 않은 탭.
  static const Color navOff = Color(0xFF4E6484);

  /// 시간표 가로줄.
  static const Color gridLine = Color(0x99A9C3E6);

  /// 하늘 위에 얹는 반투명 흰 카드의 바탕과 테두리.
  static const Color glass = Color(0x9EFFFFFF);
  static const Color glassLine = Color(0xBFFFFFFF);

  /// 위에서 아래로: 파란 하늘 → 옅은 하늘 → 노을빛.
  static const LinearGradient sky = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF8FC4FF),
      Color(0xFFBFDEFF),
      Color(0xFFE9F1FF),
      Color(0xFFFFE8DA),
    ],
    stops: [0, 0.34, 0.62, 1],
  );

  /// 흰 카드 그림자.
  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x1F2B5C9A), offset: Offset(0, 8), blurRadius: 24),
  ];
}
