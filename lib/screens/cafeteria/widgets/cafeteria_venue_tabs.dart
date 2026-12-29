import 'package:flutter/material.dart';

import '../../../widgets/field_row.dart';
import '../models/cafeteria_menu.dart';

/// 전체/학생식당/생활관식당/교직원식당 탭. [selected]가 null이면 "전체"다. 선택한 탭은
/// 파란 바탕에 흰 글자, 나머지는 테두리만 있다.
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _tab(null, '전체'),
          for (final venue in CafeteriaVenue.values)
            if (!hidden.contains(venue)) ...[
              const SizedBox(width: 8),
              _tab(venue, venue.label),
            ],
        ],
      ),
    );
  }

  Widget _tab(CafeteriaVenue? venue, String label) => PillButton(
    label: label,
    selected: venue == selected,
    onTap: () => onChanged(venue),
  );
}
