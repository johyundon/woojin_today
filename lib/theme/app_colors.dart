import 'package:flutter/material.dart';

import 'ui_colors.dart';

/// Figma 노드(6:3, 6:4, 6:5)가 스크린샷으로 평탄화되어 있어 정확한 hex 값을
/// 추출할 수 없었다. 스크린샷을 눈으로 보고 근사한 다크 테마 + 오렌지 포인트
/// 컬러 팔레트.
class AppColors {
  AppColors._();

  static const Color background = Color(0xFF0B0B0D);
  static const Color surface = Color(0xFF1C1C1F);
  static const Color border = Color(0xFF4A4A4E);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9A9A9E);
  static const Color accent = Color(0xFFFF7A29);
  static const Color disabledButton = Color(0xFF2A2A2D);
  static const Color disabledButtonText = Color(0xFF7A7A7E);
  static const Color error = Color(0xFFFF5C5C);

  // "우진이의 하루 v4" 리디자인 팔레트. 디자인 캔버스 export(standalone.html)의
  // 스와치 범례를 브라우저에서 oklch -> canvas 2d(sRGB)로 변환해 얻은 정확한
  // hex 값이며, 섹션별로 화면을 새로 만들 때 이 쪽을 쓴다(기존 토큰은 아직
  // 리디자인되지 않은 화면을 위해 그대로 둔다).
  static const Color cobalt = Color(0xFF2857E5);
  static const Color cobaltDeep = Color(0xFF173EBB);
  static const Color lime = Color(0xFFD2F66B);
  static const Color blushPink = Color(0xFFFFACBE);
  static const Color ink = Color(0xFF121212);

  // 화면들이 함께 쓰는 색. 2026-12-29 카드형 디자인에 맞춰 회색 바탕, 검정 글자,
  // 초록 버튼으로 바꿨다(같은 색이 [UiColors]에도 있다).
  static const Color green = UiColors.green;
  static const Color greenDeep = Color(0xFF075C3E);

  /// 옅은 초록 바탕(태그, 고른 항목).
  static const Color greenSoft = UiColors.greenSoft;
  static const Color greenSoftLine = Color(0xFFBFE0D2);

  /// 선택된 탭 같은 초록 글자·아이콘.
  static const Color greenText = UiColors.green;

  /// 화면 바탕.
  static const Color canvas = UiColors.background;

  /// 어두운 카드 바탕, 고른 칩.
  static const Color inkDark = UiColors.ink;

  static const Color textStrong = UiColors.ink;
  static const Color textBody = Color(0xFF3F444B);
  static const Color textSub = UiColors.sub;

  /// 안내 글자·꺼진 아이콘. 흰 카드와 회색 바탕 위에서 모두 읽히는 진하기.
  static const Color textMuted = Color(0xFF6B727D);

  /// 흰 시트·카드 안의 입력칸과 옅은 상자 바탕.
  static const Color fill = Color(0xFFF3F4F6);

  /// 비활성 버튼 바탕.
  static const Color fillDisabled = Color(0xFFE1E4E8);

  static const Color line = UiColors.line;
  static const Color checkLine = Color(0xFFC4C9D1);

  /// 지도나 다른 내용 위에 뜨는 것의 옅은 그림자. 바탕 위 카드에는 쓰지 않는다.
  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x0F14171A), offset: Offset(0, 2), blurRadius: 8),
  ];
}
