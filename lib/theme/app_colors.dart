import 'package:flutter/material.dart';

import 'sky_colors.dart';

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

  // 화면들이 함께 쓰는 색. 2026-12-28 "맑은 하늘" 디자인에 맞춰 남색 글자와
  // 하늘에 어울리는 파랑으로 바꿨다(같은 색이 [SkyColors]에도 있다).
  static const Color blue = SkyColors.blue;
  static const Color blueDeep = Color(0xFF0A4A9A);

  /// 옅은 파란 바탕(태그, 고른 항목).
  static const Color blueSoft = Color(0xFFE3EFFF);
  static const Color blueSoftLine = Color(0xFFC4DBF8);

  /// 선택된 탭 같은 파란 글자·아이콘.
  static const Color blueText = SkyColors.blue;

  /// 하늘을 깔지 않는 화면의 바탕.
  static const Color canvas = Color(0xFFF5F9FF);

  /// 어두운 카드 바탕, 고른 칩.
  static const Color inkNavy = SkyColors.navy;

  static const Color textStrong = SkyColors.navy;
  static const Color textBody = SkyColors.sub;
  static const Color textSub = Color(0xFF445C82);

  /// 안내 글자·꺼진 아이콘. 흰 카드와 하늘 위에서 모두 읽히는 진하기.
  static const Color textMuted = Color(0xFF5F7494);

  /// 흰 시트·카드 안의 입력칸과 옅은 상자 바탕.
  static const Color fill = Color(0xFFEDF4FD);

  /// 비활성 버튼 바탕.
  static const Color fillDisabled = Color(0xFFD5E1F0);

  static const Color line = Color(0xFFD7E3F3);
  static const Color checkLine = Color(0xFFB4C6DE);

  /// 카드 그림자.
  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x142B5C9A), offset: Offset(0, 4), blurRadius: 16),
  ];
}
