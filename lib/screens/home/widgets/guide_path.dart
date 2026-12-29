import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/mascot_sticker.dart';
import '../../../widgets/pressable.dart';

/// 하루 순서에서 할 일 하나.
class GuideStop {
  const GuideStop({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.field,
    required this.banner,
    required this.onTap,
    this.done = false,
  });

  /// 화면을 다시 그려도 같은 자리인지 알아보는 이름.
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final UiField field;

  /// 이 일을 할 차례일 때 맨 위에 보여 줄 칸.
  final Widget banner;

  /// 동그란 버튼이나 이름을 눌렀을 때.
  final VoidCallback onTap;

  /// 이미 지나간 일인지.
  final bool done;
}

/// 오늘 할 일을 길처럼 이어 보여 준다. 맨 위에 몇 개 했는지와 지금 할 일, 그
/// 아래에 순서대로 놓인 동그란 버튼이 있고, 우진이가 지금 자리에 서 있다.
class DayGuide extends StatelessWidget {
  const DayGuide({super.key, required this.stops, required this.current});

  final List<GuideStop> stops;

  /// 지금 할 차례인 자리의 번호.
  final int current;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: _Progress(stops: stops),
        ),
        // 다른 자리의 칸도 살려 두어 학식 메뉴를 미리 받아 둔다.
        for (final (i, stop) in stops.indexed)
          Offstage(
            key: ValueKey('guide-banner-${stop.id}'),
            offstage: i != current,
            child: TickerMode(
              enabled: i == current,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: stop.banner,
              ),
            ),
          ),
        const SizedBox(height: 10),
        _Path(stops: stops, current: current),
      ],
    );
  }
}

/// 할 일 개수만큼의 막대. 끝낸 만큼 노랗게 채운다.
class _Progress extends StatelessWidget {
  const _Progress({required this.stops});

  final List<GuideStop> stops;

  @override
  Widget build(BuildContext context) {
    final done = stops.where((s) => s.done).length;
    return Semantics(
      label: '오늘 할 일 ${stops.length}개 중 $done개 했어요',
      child: Row(
        children: [
          for (var i = 0; i < stops.length; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            Expanded(
              child: Container(
                height: 9,
                decoration: BoxDecoration(
                  color: i < done ? UiColors.yellow.color : UiColors.outline,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

const double _nodeWidth = 74;
const double _nodeHeight = 68;
const double _ring = 94;

/// 짝수 번째와 홀수 번째 버튼의 왼쪽 자리. 번갈아 놓아 길이 굽어 보인다.
double _nodeLeft(int index) => index.isEven ? 34 : 110;

class _Path extends StatelessWidget {
  const _Path({required this.stops, required this.current});

  final List<GuideStop> stops;
  final int current;

  @override
  Widget build(BuildContext context) {
    final rowHeight = 100 + extraTextHeight(context, 46);
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(painter: _DotsPainter(stops.length, rowHeight)),
        ),
        Column(
          children: [
            for (final (i, stop) in stops.indexed)
              SizedBox(
                height: rowHeight,
                child: _PathRow(stop: stop, index: i, isCurrent: i == current),
              ),
          ],
        ),
      ],
    );
  }
}

class _PathRow extends StatelessWidget {
  const _PathRow({
    required this.stop,
    required this.index,
    required this.isCurrent,
  });

  final GuideStop stop;
  final int index;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final left = _nodeLeft(index);
    // 우진이는 버튼 왼쪽에 자리가 있으면 왼쪽에, 없으면 오른쪽 끝에 선다.
    final mascotLeft = index.isOdd;
    final field = stop.done ? UiColors.yellow : stop.field;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.centerLeft,
      children: [
        if (isCurrent)
          Positioned(
            left: left - (_ring - _nodeWidth) / 2,
            child: Container(
              width: _ring,
              height: _ring,
              decoration: BoxDecoration(
                color: UiColors.page,
                shape: BoxShape.circle,
                border: Border.all(color: field.color, width: 6),
              ),
            ),
          ),
        Positioned.fill(
          child: Semantics(
            button: true,
            child: Pressable(
              key: ValueKey('guide-stop-${stop.id}'),
              onTap: stop.onTap,
              pressedScale: 0.97,
              child: Padding(
                padding: EdgeInsets.only(
                  left: left,
                  right: isCurrent && !mascotLeft ? 96 : 16,
                ),
                child: Row(
                  children: [
                    _Node(field: field, icon: stop.icon, done: stop.done),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stop.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: rowTitleStyle.copyWith(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            stop.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: rowSubStyle,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (isCurrent)
          Positioned(
            left: mascotLeft ? 14 : null,
            right: mascotLeft ? null : 16,
            child: const IgnorePointer(child: MascotFigure(height: 112)),
          ),
      ],
    );
  }
}

/// 아래쪽이 도톰한 동그란 버튼. 끝난 일은 체크로 바뀐다.
class _Node extends StatelessWidget {
  const _Node({required this.field, required this.icon, required this.done});

  final UiField field;
  final IconData icon;
  final bool done;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _nodeWidth,
    height: _nodeHeight,
    child: Stack(
      children: [
        Positioned.fill(
          top: 7,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: field.edge,
              shape: const OvalBorder(),
            ),
          ),
        ),
        Positioned.fill(
          bottom: 7,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: field.color,
              shape: const OvalBorder(),
            ),
            child: Icon(
              done ? Icons.check_rounded : icon,
              size: 34,
              color: Colors.white,
            ),
          ),
        ),
      ],
    ),
  );
}

/// 버튼과 버튼을 잇는 점선.
class _DotsPainter extends CustomPainter {
  const _DotsPainter(this.count, this.rowHeight);

  final int count;
  final double rowHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = UiColors.outline;
    Offset center(int i) =>
        Offset(_nodeLeft(i) + _nodeWidth / 2, rowHeight * (i + 0.5));
    for (var i = 0; i + 1 < count; i++) {
      final a = center(i);
      final b = center(i + 1);
      final length = (b - a).distance;
      // 버튼에 가려지지 않는 가운데 부분에만 고르게 찍는다.
      final dots = math.max(2, ((length - 78) / 17).floor() + 1);
      final from = (length - (dots - 1) * 17) / 2;
      for (var d = 0; d < dots; d++) {
        canvas.drawCircle(
          Offset.lerp(a, b, (from + d * 17) / length)!,
          5.5,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) =>
      old.count != count || old.rowHeight != rowHeight;
}
