import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../models/notice_item.dart';

/// 공지의 분류 칩 묶음 — "필독"(있으면, 초록) + 분류(학사/일반/장학/취업/마일리지/
/// 종합강의시간표/학과/행사).
/// 목록 카드가 쓴다.
class NoticeTagChips extends StatelessWidget {
  const NoticeTagChips({required this.notice, super.key});

  final NoticeItem notice;

  /// 일반·행사 칩 바탕.
  static const _eventBackground = Color(0xFFFFE6D8);

  static Color _tagBackground(NoticeTag tag) => switch (tag) {
    NoticeTag.academic => AppColors.inkDark,
    NoticeTag.general => _eventBackground,
    NoticeTag.scholarship => AppColors.greenSoft,
    NoticeTag.career => AppColors.greenSoft,
    NoticeTag.mileage => AppColors.greenSoft,
    NoticeTag.timetable => AppColors.greenSoft,
    NoticeTag.department => AppColors.greenSoft,
    NoticeTag.event => _eventBackground,
  };

  static Color _tagForeground(NoticeTag tag) => switch (tag) {
    NoticeTag.academic => Colors.white,
    NoticeTag.scholarship ||
    NoticeTag.timetable ||
    NoticeTag.department => AppColors.green,
    NoticeTag.general ||
    NoticeTag.career ||
    NoticeTag.mileage ||
    NoticeTag.event => AppColors.textStrong,
  };

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (notice.isRequired) ...[
          const _TagChip(
            label: '필독',
            background: AppColors.green,
            foreground: Colors.white,
          ),
          const SizedBox(width: 6),
        ],
        _TagChip(
          label: notice.tag.label,
          background: _tagBackground(notice.tag),
          foreground: _tagForeground(notice.tag),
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
