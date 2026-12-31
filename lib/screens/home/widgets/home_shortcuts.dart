import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';
import '../../search/app_features.dart';

/// 홈에서 바로 여는 기능들의 그림 단추 한 줄. 글자가 커서 다 안 들어가면 옆으로 민다.
class HomeShortcuts extends StatelessWidget {
  const HomeShortcuts({super.key, required this.links, required this.onNotice});

  final FeatureLinks links;

  /// 공지는 새 글 점도 함께 바꿔야 해서 홈이 연다.
  final VoidCallback onNotice;

  @override
  Widget build(BuildContext context) {
    void Function() open(AppFeature feature) =>
        () => feature.openAndRecord(context, links);
    final items = [
      ('map', '캠퍼스맵', open(AppFeatures.campusMap)),
      ('credit', '졸업학점', open(AppFeatures.graduationCredit)),
      ('rank', '학과 등수', open(AppFeatures.departmentRank)),
      ('mileage', '마일리지', open(AppFeatures.mileage)),
      if (AppFeatures.advisorReady)
        ('advisor', '교수 상담', open(AppFeatures.advisor)),
      ('notice', '공지', onNotice),
    ];
    const side = 10.0;
    // 넓은 화면에서 단추 사이가 너무 벌어지지 않게 한다.
    final fit = (MediaQuery.sizeOf(context).width - side * 2) / items.length;
    final width = math.min(math.max(fit, 56 * textGrowth(context)), 96.0);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: side),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (icon, label, onTap) in items)
            Semantics(
              button: true,
              child: Pressable(
                onTap: onTap,
                child: Container(
                  width: width,
                  color: Colors.transparent,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      SvgPicture.asset(
                        'assets/images/shortcuts/$icon.svg',
                        width: 37,
                        height: 37,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: UiColors.ink,
                          fontSize: 13,
                          height: 1.35,
                          letterSpacing: -0.6,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
