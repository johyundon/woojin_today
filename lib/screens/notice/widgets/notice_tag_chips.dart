import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/ui_colors.dart';
import '../models/notice_item.dart';

/// 공지의 분류 칩 묶음 — "필독"(있으면, 파랑) + 분류(학사/일반/장학/취업/마일리지/
/// 종합강의시간표/학과/행사).
/// 목록 카드가 쓴다.
class NoticeTagChips extends StatelessWidget {
  const NoticeTagChips({required this.notice, super.key});

  final NoticeItem notice;

  static UiField _field(NoticeTag tag) => switch (tag) {
    NoticeTag.academic => UiColors.dark,
    NoticeTag.scholarship || NoticeTag.career => UiColors.purple,
    NoticeTag.event || NoticeTag.mileage => UiColors.orange,
    NoticeTag.general || NoticeTag.timetable || NoticeTag.department =>
      const UiField(UiColors.chip, UiColors.ink, UiColors.outline),
  };

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (notice.isRequired) ...[
          const _TagChip(
            label: '필독',
            background: AppColors.blue,
            foreground: Colors.white,
          ),
          const SizedBox(width: 6),
        ],
        _TagChip(
          label: notice.tag.label,
          background: _field(notice.tag).color,
          foreground: _field(notice.tag).text,
        ),
      ],
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 12,
          height: 1.4,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
