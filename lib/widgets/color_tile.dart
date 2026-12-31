import 'package:flutter/material.dart';

import '../screens/home/widgets/home_object.dart';
import '../theme/ui_colors.dart';
import 'pressable.dart';

/// 화면마다 가장 중요한 것 하나를 담는 큰 칸. 노랑(또는 [vivid]면 남보라)으로
/// 칠하고 오른쪽 아래에 입체 그림을 놓는다. 홈의 큰 칸과 같은 모양이다.
class ColorTile extends StatelessWidget {
  const ColorTile({
    super.key,
    required this.child,
    required this.object,
    this.objectSize = 120,
    this.vivid = false,
    this.onTap,
  });

  /// 글. 그림과 겹치지 않게 오른쪽 여백은 쓰는 쪽에서 둔다.
  final Widget child;
  final HomeObject object;
  final double objectSize;
  final bool vivid;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tile = Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: vivid ? UiColors.indigoGradient : UiColors.yellowGradient,
      ),
      child: Stack(
        children: [
          Positioned(
            right: 12,
            bottom: 8,
            child: HomeObjectImage(object, size: objectSize),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 20, 20),
            child: child,
          ),
        ],
      ),
    );
    final onTap = this.onTap;
    if (onTap == null) return tile;
    return Semantics(
      button: true,
      child: Pressable(onTap: onTap, pressedScale: 0.98, child: tile),
    );
  }
}

/// [ColorTile] 위의 작은 글과 큰 제목.
const TextStyle tileLabelStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 15,
  height: 1.3,
  letterSpacing: -0.3,
  fontWeight: FontWeight.w600,
);
const TextStyle tileTitleStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 27,
  height: 1.25,
  letterSpacing: -1,
  fontWeight: FontWeight.w700,
);

/// 노란 칸 위의 설명, 남보라 칸 위의 옅은 글.
const Color onYellowSoft = Color(0xFF5E4A00);
const Color onIndigoSoft = Color(0xFFD9D6FF);
