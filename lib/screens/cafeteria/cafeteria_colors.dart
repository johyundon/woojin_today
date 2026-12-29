import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'models/cafeteria_menu.dart';

/// 학식 화면(디자인 "07 학식")에서만 쓰는 색. 공통 색은 [AppColors]에 있고,
/// 여기에는 거기에 없는 값만 디자인에서 그대로 옮겨 둔다.
class CafeteriaColors {
  CafeteriaColors._();

  /// 메뉴 카드 식당 태그의 (바탕, 글자) 색. 식당마다 다르게 — 학생식당 파랑,
  /// 생활관식당 주황, 교직원식당 청록(디자인 "Tag").
  static (Color, Color) tagColors(CafeteriaVenue venue) => switch (venue) {
    CafeteriaVenue.dorm => (const Color(0xFFFFE9D6), const Color(0xFF9A4300)),
    CafeteriaVenue.staff => (const Color(0xFFE0F1F5), const Color(0xFF0D4F5E)),
    CafeteriaVenue.student ||
    CafeteriaVenue.cafe => (AppColors.blueSoft, AppColors.blueText),
  };
}
