import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/pressable.dart';

/// 홈의 한 묶음("오늘 점심", "학교 공지"). 위 묶음과는 회색 띠로 나눈다.
class HomeSection extends StatelessWidget {
  const HomeSection({
    super.key,
    required this.title,
    required this.moreLabel,
    required this.onMore,
    required this.child,
  });

  final String title;

  /// 제목 오른쪽 단추("모두 보기").
  final String moreLabel;
  final VoidCallback onMore;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: UiColors.chip, width: 9)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: cardTitleStyle)),
            Pressable(
              onTap: onMore,
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                color: Colors.transparent,
                child: Text(
                  moreLabel,
                  style: rowSubStyle.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        child,
      ],
    ),
  );
}
