import 'package:flutter/material.dart';

import '../theme/ui_colors.dart';
import 'app_card.dart';
import 'pressable.dart';
import 'word_text.dart';

/// 줄 맨 앞의 색 칸. [child]에 아이콘이나 날짜를 넣는다.
class FieldBubble extends StatelessWidget {
  const FieldBubble({super.key, required this.field, required this.child});

  /// 아이콘 하나를 넣은 칸.
  FieldBubble.icon({super.key, required this.field, required IconData icon})
    : child = Icon(icon, size: 24, color: Colors.white);

  /// "5 / 목"처럼 날짜를 넣은 칸.
  FieldBubble.date({
    super.key,
    required this.field,
    required int day,
    required String weekday,
  }) : child = FittedBox(
         fit: BoxFit.scaleDown,
         child: Column(
           mainAxisSize: MainAxisSize.min,
           children: [
             Text(
               '$day',
               style: TextStyle(
                 color: field.text,
                 fontSize: 16,
                 height: 1.15,
                 fontWeight: FontWeight.w800,
               ),
             ),
             Text(
               weekday,
               style: TextStyle(
                 color: field.text,
                 fontSize: 12,
                 height: 1.2,
                 fontWeight: FontWeight.w700,
               ),
             ),
           ],
         ),
       );

  final UiField field;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: 46,
    height: 46,
    alignment: Alignment.center,
    decoration: thickBox(field, depth: 3),
    child: child,
  );
}

/// 색 칸, 제목과 설명, 오른쪽 표시로 된 한 줄. 흰 바탕이나 [AppCard] 안에 놓는다.
class FieldRow extends StatelessWidget {
  const FieldRow({
    super.key,
    required this.leading,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.titleLines = 2,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;
  final int titleLines;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    final trailing = this.trailing;
    return Pressable(
      onTap: onTap,
      child: Container(
        // 빈 곳도 눌리게 투명 바탕을 깐다.
        color: Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WordText(
                    title,
                    maxLines: titleLines,
                    overflow: TextOverflow.ellipsis,
                    style: rowTitleStyle,
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: rowSubStyle,
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing],
          ],
        ),
      ),
    );
  }
}

/// "아침 | 점심 | 저녁"처럼 하나만 고르는 도톰한 단추.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Pressable(
      onTap: onTap,
      child: Container(
        // 테두리가 있는 쪽과 없는 쪽의 크기를 맞춘다.
        padding: selected
            ? const EdgeInsets.fromLTRB(17, 11, 17, 9)
            : const EdgeInsets.fromLTRB(15, 9, 15, 9),
        decoration: selected ? thickBox(UiColors.fieldBlue) : thickOutlineBox(),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : UiColors.sub,
            fontSize: 15,
            height: 1.3,
            letterSpacing: -0.3,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}
