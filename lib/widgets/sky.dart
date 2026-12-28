import 'package:flutter/material.dart';

import '../theme/sky_colors.dart';

/// 네 탭 화면 뒤에 까는 하늘. 화면을 스크롤해도 하늘과 구름은 그대로 있다.
/// [bigClouds]는 홈에서만 켠다(다른 화면은 위쪽에 작은 구름 하나). 제목 줄이
/// 버튼으로 차 있는 화면은 [smallCloud]를 꺼서 구름이 버튼 뒤에 비치지 않게 한다.
class SkyBackground extends StatelessWidget {
  const SkyBackground({
    super.key,
    required this.child,
    this.bigClouds = false,
    this.smallCloud = true,
  });

  final Widget child;
  final bool bigClouds;
  final bool smallCloud;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: SkyColors.sky),
      child: CustomPaint(
        painter: _CloudPainter(
          bigClouds: bigClouds,
          smallCloud: smallCloud,
          top: MediaQuery.paddingOf(context).top,
        ),
        child: child,
      ),
    );
  }
}

class _CloudPainter extends CustomPainter {
  const _CloudPainter({
    required this.bigClouds,
    required this.smallCloud,
    required this.top,
  });

  final bool bigClouds;
  final bool smallCloud;

  /// 상태 표시줄 높이. 구름을 제목 줄 옆에 맞춘다.
  final double top;

  /// 아랫변이 평평한 구름 하나. [left]·[bottom]은 왼쪽 아래 모서리.
  void _cloud(
    Canvas canvas,
    double left,
    double bottom,
    double width,
    double opacity,
  ) {
    final h = width * 0.4;
    final path = Path()
      ..addRRect(
        RRect.fromLTRBAndCorners(
          left,
          bottom - h * 0.45,
          left + width,
          bottom,
          topLeft: Radius.circular(h * 0.45),
          topRight: Radius.circular(h * 0.45),
        ),
      );
    for (final (x, r) in [(0.27, 0.42), (0.56, 0.62), (0.8, 0.34)]) {
      path.addOval(
        Rect.fromCircle(
          center: Offset(left + width * x, bottom - h * 0.38),
          radius: h * r,
        ),
      );
    }
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(left, 0, left + width, bottom))
      ..drawPath(path, Paint()..color = Colors.white.withValues(alpha: opacity))
      ..restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!bigClouds) {
      if (smallCloud) {
        _cloud(canvas, size.width * 0.44, top + 38, 84, 0.45);
      }
      return;
    }
    _cloud(canvas, size.width * 0.43, top + 46, 82, 0.45);
    _cloud(canvas, -30, top + 132, 122, 0.5);
    _cloud(canvas, size.width - 172, top + 254, 210, 0.9);
  }

  @override
  bool shouldRepaint(_CloudPainter old) =>
      old.bigClouds != bigClouds ||
      old.smallCloud != smallCloud ||
      old.top != top;
}

/// 하늘 위에 얹는 카드. 보통은 뒤가 비치는 흰색이고, [solid]면 그림자가 있는
/// 흰 카드(그 화면에서 가장 먼저 봐야 할 것 하나에만 쓴다).
class SkyCard extends StatelessWidget {
  const SkyCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.solid = false,
    this.radius = 26,
    this.height,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool solid;
  final double radius;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: solid ? Colors.white : SkyColors.glass,
        borderRadius: BorderRadius.circular(radius),
        border: solid ? null : Border.all(color: SkyColors.glassLine),
        boxShadow: solid ? SkyColors.cardShadow : null,
      ),
      child: child,
    );
  }
}

/// 탭 화면 맨 위의 큰 제목 글자("시간표", "11월", "전체").
const TextStyle skyTitleStyle = TextStyle(
  color: SkyColors.navy,
  fontSize: 28,
  height: 1.3,
  fontWeight: FontWeight.w800,
  letterSpacing: -1.1,
);
