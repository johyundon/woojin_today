import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';

/// 홈 화면 "다음 수업" 카드 아래 나란히 놓이는 작은 정사각 카드 (v7 디자인 12·13).
/// 네모 아이콘 + 라벨 → 제목(세 줄까지) → 맨 아래 [footer] 순서.
/// 바탕·글자 색을 받아서 남색 "학과 등수" 카드와 연한 파랑 "오늘 점심" 카드에 함께 쓴다.
class HomeMiniCard extends StatelessWidget {
  const HomeMiniCard({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.labelColor,
    required this.title,
    required this.titleColor,
    required this.footer,
    required this.onTap,
    required this.backgroundColor,
    this.borderColor,
    this.iconBackground = Colors.white,
    this.titleFontSize = 16,
    this.titleMaxLines = 3,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final Color labelColor;
  final String title;
  final Color titleColor;
  final Widget footer;
  final VoidCallback onTap;
  final Color backgroundColor;

  /// 테두리 색. null이면 테두리 없음.
  final Color? borderColor;

  /// 아이콘 상자 바탕색.
  final Color iconBackground;

  /// 제목 글자 크기·최대 줄 수. Figma "03 홈"에서 일정 카드는 16·세 줄,
  /// 점심 카드는 20·두 줄이다.
  final double titleFontSize;
  final int titleMaxLines;

  Widget _title(double growth) {
    final text = Text(
      title,
      maxLines: growth > 1 && titleFontSize >= 20 ? 3 : titleMaxLines,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: titleColor,
        fontSize: titleFontSize,
        height: titleFontSize >= 20 ? 1.4 : 1.5,
        letterSpacing: -titleFontSize * 0.02,
        fontWeight: FontWeight.w700,
      ),
    );
    // 줄을 나눠 적은 안내 문구("오늘의 메뉴는\n뭘까요?")는 글자를 키워도 줄이 더
    // 접히지 않게, 폭을 넘으면 줄여서 보여 준다.
    return title.contains('\n')
        ? FittedBox(fit: BoxFit.scaleDown, child: text)
        : text;
  }

  @override
  Widget build(BuildContext context) {
    final border = borderColor;
    final growth = textGrowth(context);
    return Pressable(
      onTap: onTap,
      child: Container(
        // 글자를 키운 휴대폰에서는 제목 세 줄이 들어가게 늘린다(72는 위아래 여백과
        // 아이콘 줄, 101은 제목 20 세 줄 + 아래 줄). 나란한 두 카드 높이는 늘 같다.
        height: growth > 1 ? math.max(171, 72 + 101 * growth) : 171,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: border == null ? null : Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 16, color: iconColor),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: labelColor,
                      fontSize: 12,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _title(growth),
            const Spacer(),
            footer,
          ],
        ),
      ),
    );
  }
}
