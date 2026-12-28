import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../theme/sky_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../utils/time_format.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/sky.dart';

/// 오늘 수업을 시간 순서로 늘어놓은 띠. 지금 듣거나 다음에 들을 [next]를 파랗게
/// 칠한다. 네 과목이 넘으면 옆으로 밀어서 본다. 누르면 [onTap](시간표)으로 간다.
class TodayStrip extends StatelessWidget {
  const TodayStrip({
    super.key,
    required this.classes,
    required this.next,
    required this.onTap,
  });

  final List<TodayClass> classes;
  final TodayClass? next;
  final VoidCallback onTap;

  /// 한 칸의 최소 폭. 과목 이름 다섯 글자가 한 줄에 들어간다.
  static const double _minWidth = 80;

  /// "9시", "10:45".
  static String _time(int minutes) =>
      minutes % 60 == 0 ? '${minutes ~/ 60}시' : formatMinutesAsTime(minutes);

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: SkyCard(
        height: 104 + extraTextHeight(context, 66),
        padding: const EdgeInsets.all(8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = math.max(
              _minWidth,
              constraints.maxWidth / classes.length,
            );
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final c in classes)
                    SizedBox(width: width, child: _cell(c)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _cell(TodayClass item) {
    final active = identical(item, next);
    final color = active ? Colors.white : SkyColors.navy;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: active
          ? BoxDecoration(
              color: SkyColors.blue,
              borderRadius: BorderRadius.circular(18),
            )
          : null,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _time(item.slot.startMinutes),
            maxLines: 1,
            style: TextStyle(
              color: color,
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.course.courseName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color,
              fontSize: 15,
              height: 1.3,
              letterSpacing: -0.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
