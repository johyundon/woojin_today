import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/pressable.dart';
import '../models/calendar_event.dart';

/// 일정 화면의 월간 달력. 하루짜리 일정은 날짜 아래에 점으로, 며칠 이어지는 일정은
/// 이어진 막대로 그린다. 일정 이름은 아래 목록에서 보여준다.
///
/// 오늘은 검은 동그라미고, 고른 날([selectedDay])에는 테두리를 두른다.
class CalendarCircleGrid extends StatelessWidget {
  const CalendarCircleGrid({
    required this.focusedMonth,
    required this.events,
    required this.selectedDay,
    required this.today,
    required this.onDaySelected,
    super.key,
  });

  final DateTime focusedMonth;

  /// 보고 있는 달과 겹치는 일정 전체.
  final List<CalendarEvent> events;

  /// 눌러서 고른 날짜(일). 고르지 않았거나 다른 달을 보고 있으면 null.
  final int? selectedDay;

  /// "오늘" 기준 날짜(테스트에서 고정할 수 있게 주입받는다).
  final DateTime today;

  final ValueChanged<int> onDaySelected;

  /// 이보다 긴 일정(방학 등)은 달력이 막대로 덮이지 않게 시작하는 날과 끝나는
  /// 날에만 점을 찍는다.
  static const int _longEventDays = 14;

  /// 날짜 아래에 그리는 줄 수. 넘치는 일정은 아래 목록에서만 보인다.
  static const int _lanes = 2;

  static DateTime _utc(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  /// 한 주의 표시를 줄로 나눈다. 먼저 시작한(같으면 더 긴) 일정부터 겹치지 않는
  /// 윗줄에 놓는다. 값은 요일 칸(0~6)의 처음과 끝, 색, 앞뒤로 이어지는지.
  List<List<_Mark>> _marksOf(int week, int leadingBlanks) {
    final first = DateTime.utc(
      focusedMonth.year,
      focusedMonth.month,
      week * 7 - leadingBlanks + 1,
    );
    final monthEnd = DateTime.utc(focusedMonth.year, focusedMonth.month + 1, 0);
    final monthStart = DateTime.utc(focusedMonth.year, focusedMonth.month);
    final sorted = [...events]
      ..sort((a, b) {
        final byStart = _utc(a.startDate).compareTo(_utc(b.startDate));
        return byStart != 0
            ? byStart
            : _utc(b.endDate).compareTo(_utc(a.endDate));
      });
    final lanes = List.generate(_lanes, (_) => <_Mark>[]);
    void place(DateTime from, DateTime to, Color color) {
      final start = from.isBefore(monthStart) ? monthStart : from;
      final end = to.isAfter(monthEnd) ? monthEnd : to;
      final a = start.difference(first).inDays;
      final b = end.difference(first).inDays;
      if (b < 0 || a > 6 || b < a) return;
      final mark = _Mark(
        a < 0 ? 0 : a,
        b > 6 ? 6 : b,
        color,
        isStart: a >= 0 && start == from,
        isEnd: b <= 6 && end == to,
      );
      for (final lane in lanes) {
        // 하루짜리 색 점이 겹치면 하나로 합친다.
        if (lane.any((m) => m == mark)) {
          return;
        }
        if (lane.every((m) => m.to < mark.from || m.from > mark.to)) {
          lane.add(mark);
          return;
        }
      }
    }

    for (final event in sorted) {
      final from = _utc(event.startDate);
      final to = _utc(event.endDate);
      if (to.difference(from).inDays >= _longEventDays) {
        if (!from.isBefore(monthStart)) place(from, from, event.color);
        if (!to.isAfter(monthEnd)) place(to, to, event.color);
      } else {
        place(from, to, event.color);
      }
    }
    return lanes;
  }

  bool _hasEvent(DateTime date) {
    final day = _utc(date);
    return events.any(
      (e) => !_utc(e.startDate).isAfter(day) && !_utc(e.endDate).isBefore(day),
    );
  }

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(
      focusedMonth.year,
      focusedMonth.month,
    );
    // DateTime.weekday는 월=1~일=7이라, 일요일 시작 격자의 앞 빈칸 수는 % 7.
    final leadingBlanks =
        DateTime(focusedMonth.year, focusedMonth.month).weekday % 7;
    final weekCount = ((leadingBlanks + daysInMonth) / 7).ceil();

    return Column(
      children: [
        Row(
          children: [
            for (final (i, label) in weekdayLabelsSunFirst.indexed)
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: i == 0 ? UiColors.sunday : UiColors.sub,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var week = 0; week < weekCount; week++)
          Stack(
            children: [
              Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    Expanded(
                      child: _cell(
                        context,
                        week * 7 + col - leadingBlanks + 1,
                        daysInMonth,
                        isSunday: col == 0,
                      ),
                    ),
                ],
              ),
              for (final (i, lane) in _marksOf(week, leadingBlanks).indexed)
                Positioned(
                  left: 0,
                  right: 0,
                  top: _box(context) + 5 + i * 7,
                  height: 5,
                  child: IgnorePointer(
                    child: CustomPaint(painter: _LanePainter(lane)),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  /// 날짜 칸 한 변.
  static double _box(BuildContext context) => 36 + extraTextHeight(context, 20);

  Widget _cell(
    BuildContext context,
    int day,
    int daysInMonth, {
    required bool isSunday,
  }) {
    final circle = _box(context);
    final height = circle + 19;
    if (day < 1 || day > daysInMonth) return SizedBox(height: height);

    final date = DateTime(focusedMonth.year, focusedMonth.month, day);
    final isToday = DateUtils.isSameDay(date, today);
    final selected = day == selectedDay;
    return Semantics(
      button: true,
      selected: selected,
      label: [
        '${date.month}월 $day일',
        if (isToday) '오늘',
        if (_hasEvent(date)) '일정 있음',
      ].join(', '),
      excludeSemantics: true,
      child: Pressable(
        onTap: () => onDaySelected(day),
        pressedScale: 0.9,
        child: Container(
          height: height,
          // 칠한 칸 밖을 눌러도 되도록 칸 전체에 투명 바탕을 깐다.
          color: Colors.transparent,
          child: Column(
            children: [
              const SizedBox(height: 2),
              Container(
                width: circle,
                height: circle,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                alignment: Alignment.center,
                // 오늘은 검은 동그라미, 고른 날은 테두리만.
                decoration: isToday
                    ? const BoxDecoration(
                        color: UiColors.ink,
                        shape: BoxShape.circle,
                      )
                    : selected
                    ? BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: UiColors.ink, width: 2.5),
                      )
                    : null,
                child: Text(
                  '$day',
                  style: TextStyle(
                    color: isToday
                        ? Colors.white
                        : isSunday
                        ? UiColors.sunday
                        : UiColors.ink,
                    fontSize: 15.5,
                    height: 1.2,
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 한 주 안에서 [from]~[to]번째 칸(0~6)에 그리는 표시 하나.
@immutable
class _Mark {
  const _Mark(
    this.from,
    this.to,
    this.color, {
    required this.isStart,
    required this.isEnd,
  });

  final int from;
  final int to;
  final Color color;

  /// 이 주에서 시작하고 끝나는지. 아니면 그쪽 끝을 화면 끝까지 잇는다.
  final bool isStart;
  final bool isEnd;

  @override
  bool operator ==(Object other) =>
      other is _Mark &&
      other.from == from &&
      other.to == to &&
      other.color == color &&
      other.isStart == isStart &&
      other.isEnd == isEnd;

  @override
  int get hashCode => Object.hash(from, to, color, isStart, isEnd);
}

/// 날짜 아래 한 줄의 점과 막대.
class _LanePainter extends CustomPainter {
  const _LanePainter(this.marks);

  final List<_Mark> marks;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 7;
    final h = size.height;
    for (final m in marks) {
      final single = m.from == m.to && m.isStart && m.isEnd;
      final left = single
          ? (m.from + 0.5) * cell - h / 2
          : m.from * cell + (m.isStart ? cell * 0.22 : 0);
      final right = single
          ? left + h
          : (m.to + 1) * cell - (m.isEnd ? cell * 0.22 : 0);
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          left,
          0,
          right,
          h,
          topLeft: Radius.circular(m.isStart ? h / 2 : 0),
          bottomLeft: Radius.circular(m.isStart ? h / 2 : 0),
          topRight: Radius.circular(m.isEnd ? h / 2 : 0),
          bottomRight: Radius.circular(m.isEnd ? h / 2 : 0),
        ),
        Paint()..color = m.color,
      );
    }
  }

  @override
  bool shouldRepaint(_LanePainter old) => !listEquals(old.marks, marks);
}

/// 일정 색 [background] 위에서 더 잘 읽히는 글자색(검정 또는 흰색).
Color onEventColor(Color background) {
  final l = background.computeLuminance();
  // 명암비 (밝은 쪽 + 0.05) / (어두운 쪽 + 0.05)를 서로 견준다.
  final onInk = (l + 0.05) / (UiColors.ink.computeLuminance() + 0.05);
  return onInk > 1.05 / (l + 0.05) ? UiColors.ink : Colors.white;
}
