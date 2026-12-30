import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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
    this.doneIcon = Icons.check_rounded,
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
  final IconData doneIcon;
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
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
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
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: stop.banner,
              ),
            ),
          ),
        const SizedBox(height: 14),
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
                height: 8,
                decoration: BoxDecoration(
                  color: i < done ? UiColors.yellow.color : UiColors.outline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ],
          const SizedBox(width: 10),
          ExcludeSemantics(
            child: Text(
              '$done/${stops.length}',
              style: rowSubStyle.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const double _node = 68;

/// 노란 버튼 위의 체크 표시. 흰색은 잘 안 보여 진한 갈색을 쓴다.
const Color _onYellow = Color(0xFF6B4300);

/// 버튼 아래로 보이는 두께.
const double _nodeDepth = 7;

/// 지금 버튼을 두르는 테두리가 버튼에서 떨어진 거리(테두리 두께 5 포함).
const double _ringGap = 11;

/// 짝수 번째와 홀수 번째 버튼의 왼쪽 자리. 번갈아 놓아 길이 굽어 보인다.
double _nodeLeft(int index) => index.isEven ? 36 : 112;

class _Path extends StatelessWidget {
  const _Path({required this.stops, required this.current});

  final List<GuideStop> stops;
  final int current;

  @override
  Widget build(BuildContext context) {
    final rowHeight = 102 + extraTextHeight(context, 70);
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _DotsPainter([
              for (final stop in stops) stop.done,
            ], rowHeight),
          ),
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
            left: left - _ringGap,
            child: Container(
              width: _node + 2 * _ringGap,
              height: _node + _nodeDepth + 2 * _ringGap,
              decoration: BoxDecoration(
                color: UiColors.page,
                borderRadius: BorderRadius.circular(_node / 2 + _ringGap),
                border: Border.all(color: field.color, width: 5),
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
                  right: isCurrent && !mascotLeft ? 100 : 20,
                ),
                child: Row(
                  children: [
                    _Node(
                      field: field,
                      icon: stop.done ? stop.doneIcon : stop.icon,
                    ),
                    SizedBox(width: isCurrent ? 23 : 18),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stop.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            // 지금 것은 크게, 끝난 것은 옅게 적는다.
                            style: rowTitleStyle.copyWith(
                              color: stop.done && !isCurrent
                                  ? UiColors.sub
                                  : UiColors.ink,
                              fontSize: isCurrent ? 19 : 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            stop.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: isCurrent
                                ? rowSubStyle.copyWith(
                                    color: UiColors.ink,
                                    fontWeight: FontWeight.w600,
                                  )
                                : rowSubStyle,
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
            left: mascotLeft ? 18 : null,
            right: mascotLeft ? null : 20,
            child: const IgnorePointer(child: _StandingMascot()),
          ),
      ],
    );
  }
}

/// 지금 자리에 선 우진이. 발밑에 그림자가 있고, 자리가 바뀌면 통통 튀며 나타난다.
class _StandingMascot extends StatelessWidget {
  const _StandingMascot();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.7, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 450),
    curve: Curves.easeOutBack,
    builder: (context, scale, child) => Transform.scale(
      scale: scale,
      alignment: Alignment.bottomCenter,
      child: child,
    ),
    child: Stack(
      alignment: Alignment.bottomCenter,
      children: [
        Container(
          width: 52,
          height: 9,
          decoration: const ShapeDecoration(
            color: UiColors.outline,
            shape: OvalBorder(),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(bottom: 4),
          child: MascotFigure(height: 106),
        ),
      ],
    ),
  );
}

/// 아래쪽이 도톰한 동그란 버튼.
class _Node extends StatelessWidget {
  const _Node({required this.field, required this.icon});

  final UiField field;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: _node,
    height: _node + _nodeDepth,
    alignment: Alignment.topCenter,
    decoration: BoxDecoration(
      color: field.edge,
      borderRadius: BorderRadius.circular(_node / 2),
    ),
    child: Container(
      width: _node,
      height: _node,
      decoration: BoxDecoration(color: field.color, shape: BoxShape.circle),
      child: Icon(
        icon,
        size: 34,
        color: identical(field, UiColors.yellow) ? _onYellow : Colors.white,
      ),
    ),
  );
}

/// 버튼과 버튼을 잇는 점선. 지나온 길은 노랗게 칠한다.
class _DotsPainter extends CustomPainter {
  const _DotsPainter(this.done, this.rowHeight);

  /// 자리마다 끝났는지.
  final List<bool> done;
  final double rowHeight;

  @override
  void paint(Canvas canvas, Size size) {
    Offset center(int i) =>
        Offset(_nodeLeft(i) + _node / 2, rowHeight * (i + 0.5));
    for (var i = 0; i + 1 < done.length; i++) {
      final paint = Paint()
        ..color = done[i] ? UiColors.yellow.color : UiColors.outline;
      final a = center(i);
      final b = center(i + 1);
      final length = (b - a).distance;
      // 버튼에 가려지지 않는 가운데 부분에만 고르게 찍는다.
      final dots = math.max(2, ((length - 88) / 15).floor() + 1);
      final from = (length - (dots - 1) * 15) / 2;
      for (var d = 0; d < dots; d++) {
        canvas.drawCircle(
          Offset.lerp(a, b, (from + d * 15) / length)!,
          5,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) =>
      !listEquals(old.done, done) || old.rowHeight != rowHeight;
}
