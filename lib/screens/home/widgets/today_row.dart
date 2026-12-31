import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/word_text.dart';

/// 홈 목록의 묶음 이름("이어지는 수업", "챙길 것").
class TodayHeading extends StatelessWidget {
  const TodayHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 30, 24, 6),
    child: Text(
      text,
      style: const TextStyle(
        color: UiColors.sub,
        fontSize: 15,
        height: 1.4,
        letterSpacing: -0.3,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// 홈 목록의 한 줄. 왼쪽에 언제인지, 가운데 얇은 색 줄, 오른쪽에 무엇인지 적는다.
/// 수업과 챙길 일정이 같은 모양을 쓴다.
class TodayRow extends StatelessWidget {
  const TodayRow({
    super.key,
    required this.when,
    required this.color,
    required this.title,
    required this.onTap,
    this.detail,
    this.whenColor = UiColors.ink,
  });

  final String when;
  final Color whenColor;
  final Color color;
  final String title;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    pressedScale: 0.98,
    child: Container(
      color: Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 9),
      child: IntrinsicHeight(
        child: Row(
          children: [
            SizedBox(
              width: 62 * textGrowth(context),
              child: Text(
                when,
                style: todayTitleStyle.copyWith(
                  color: whenColor,
                  fontSize: 15.5,
                  letterSpacing: -0.4,
                ),
              ),
            ),
            Container(
              width: 4,
              constraints: const BoxConstraints(minHeight: 34),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WordText(
                    title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: todayTitleStyle,
                  ),
                  if (detail case final text?)
                    WordText(text, style: todaySubStyle),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

const TextStyle todayTitleStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 17,
  height: 1.4,
  letterSpacing: -0.5,
  fontWeight: FontWeight.w700,
);
const TextStyle todaySubStyle = TextStyle(
  color: UiColors.sub,
  fontSize: 15,
  height: 1.45,
  letterSpacing: -0.3,
  fontWeight: FontWeight.w500,
);
