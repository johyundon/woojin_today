import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../widgets/pressable.dart';
import '../models/cafeteria_menu.dart';

/// 전체/학생식당/생활관식당/교직원식당 탭. [selected]가 null이면 "전체"다. 날짜·끼니
/// 단추와 헷갈리지 않게 고른 것만 검고 굵은 글자로 표시하고, 폭이 모자라면 줄인다.
class CafeteriaVenueTabs extends StatelessWidget {
  const CafeteriaVenueTabs({
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final CafeteriaVenue? selected;
  final ValueChanged<CafeteriaVenue?> onChanged;

  /// 탭에서 숨기는 식당. 카페는 학교 사이트에 메뉴가 없어 늘 비어 있었다.
  static const hidden = {CafeteriaVenue.cafe};

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomLeft,
        child: Row(
          children: [
            _tab(null, '전체'),
            for (final venue in CafeteriaVenue.values)
              if (!hidden.contains(venue)) _tab(venue, venue.label),
          ],
        ),
      ),
    );
  }

  Widget _tab(CafeteriaVenue? venue, String label) {
    final on = venue == selected;
    return Semantics(
      button: true,
      selected: on,
      child: Pressable(
        onTap: () => onChanged(venue),
        child: Container(
          color: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              color: on ? UiColors.ink : const Color(0xFF85868F),
              fontSize: 16,
              height: 1.3,
              letterSpacing: -0.4,
              fontWeight: on ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
