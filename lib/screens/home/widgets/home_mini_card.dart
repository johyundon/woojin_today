import 'package:flutter/material.dart';

import '../../../theme/sky_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/sky.dart';

/// 홈 아래쪽에 나란히 놓이는 반투명 작은 카드의 틀("오늘 점심"과 다가오는 일정).
/// 나란한 두 카드 높이가 늘 같도록 높이를 정해 두고, 글자를 키우면 함께 늘린다.
class HomeMiniCard extends StatelessWidget {
  const HomeMiniCard({
    super.key,
    required this.onTap,
    required this.children,
    this.footer,
  });

  final VoidCallback onTap;

  /// 위에서부터 쌓는 내용.
  final List<Widget> children;

  /// 카드 맨 아래에 붙는 내용.
  final Widget? footer;

  /// 카드 위쪽 작은 제목.
  static const labelStyle = TextStyle(
    color: SkyColors.navy,
    fontSize: 15,
    height: 1.35,
    letterSpacing: -0.3,
    fontWeight: FontWeight.w600,
  );

  /// 날짜·식당 같은 작은 글자.
  static const subStyle = TextStyle(
    color: SkyColors.sub,
    fontSize: 14,
    height: 1.4,
    fontWeight: FontWeight.w500,
  );

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: SkyCard(
        height: 190 + extraTextHeight(context, 156),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [...children, const Spacer(), ?footer],
        ),
      ),
    );
  }
}
