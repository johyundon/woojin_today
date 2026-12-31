import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../widgets/field_row.dart';
import '../../notice/models/notice_item.dart';

/// "2026.11.06" → "11월 6일".
String shortNoticeDate(String date) {
  final parts = date.split('.').map(int.tryParse).toList();
  return parts.length == 3 && !parts.contains(null)
      ? '${parts[1]}월 ${parts[2]}일'
      : date;
}

/// 일정 화면의 공지 한 줄.
class NoticeRow extends StatelessWidget {
  const NoticeRow({super.key, required this.notice, required this.onTap});

  final NoticeItem notice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FieldRow(
    leading: FieldBubble.icon(
      field: UiColors.pinkRed,
      icon: Icons.campaign_rounded,
    ),
    title: notice.title,
    subtitle: '${notice.tag.label} 공지, ${shortNoticeDate(notice.date)}',
    trailing: notice.isNew
        ? Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: UiColors.red,
              shape: BoxShape.circle,
            ),
          )
        : null,
    onTap: onTap,
  );
}
