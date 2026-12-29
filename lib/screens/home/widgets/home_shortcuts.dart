import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/pressable.dart';
import '../../search/app_features.dart';

/// 홈의 바로가기 카드. 자주 쓰는 기능을 한 줄에 네 개씩 보여준다.
class HomeShortcuts extends StatelessWidget {
  const HomeShortcuts({super.key, required this.onOpen});

  final ValueChanged<AppFeature> onOpen;

  /// 칸이 좁아 홈에서는 짧은 이름을 쓴다.
  static final _items = [
    (feature: AppFeatures.cafeteria, label: '학식'),
    (feature: AppFeatures.notice, label: '공지'),
    (feature: AppFeatures.campusMap, label: '캠퍼스맵'),
    (feature: AppFeatures.graduationCredit, label: '졸업 학점'),
    (feature: AppFeatures.departmentRank, label: '내 등수'),
    (feature: AppFeatures.mileage, label: '마일리지'),
    if (AppFeatures.advisorReady) (feature: AppFeatures.advisor, label: '상담'),
    (feature: AppFeatures.weather, label: '날씨'),
  ];

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      child: FeatureGrid(
        children: [
          for (final item in _items)
            FeatureCell(
              icon: item.feature.icon,
              color: item.feature.color,
              label: item.label,
              onTap: () => onOpen(item.feature),
            ),
        ],
      ),
    );
  }
}

/// 한 줄에 네 칸. 다섯 번째부터는 다음 줄로 넘어간다.
class FeatureGrid extends StatelessWidget {
  const FeatureGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        children: [
          for (final child in children)
            SizedBox(width: constraints.maxWidth / 4, child: child),
        ],
      ),
    );
  }
}

/// 기능 하나: 색 아이콘과 이름. 홈과 전체 화면이 같이 쓴다.
class FeatureCell extends StatelessWidget {
  const FeatureCell({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      pressedScale: 0.92,
      child: Container(
        // 아이콘과 글자 사이 빈 곳도 눌리게 투명 바탕을 깐다.
        color: Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        child: Column(
          children: [
            Icon(icon, color: color, size: 27),
            const SizedBox(height: 6),
            // "지도교수 상담"처럼 긴 이름은 글자를 키워도 "…" 없이 줄여서 보인다.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: const TextStyle(
                  color: UiColors.ink,
                  fontSize: 13,
                  height: 1.4,
                  letterSpacing: -0.2,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
