import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/pressable.dart';
import '../models/calendar_event.dart';

/// "챙길 것" 화면의 월간 달력. 일정이 시작하는 날은 그 일정 색으로 칠하고, 이어지는
/// 날과 겹친 일정은 날짜 아래에 점으로 찍는다. 일정 이름은 아래 목록에서 보여준다.
///
/// 오늘은 검은 칸이고, 고른 날([selectedDay])에는 테두리를 두른다.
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

  /// 이보다 긴 일정(방학 등)은 달력이 온통 점이 되지 않게 시작하는 날과 끝나는
  /// 날에만 표시한다.
  static const int _longEventDays = 7;

  /// 한 날짜에 찍는 점의 최대 개수.
  static const int _maxDots = 3;

  bool _isOn(CalendarEvent event, DateTime date) {
    final start = DateUtils.dateOnly(event.startDate);
    final end = DateUtils.dateOnly(event.endDate);
    if (date == start || date == end) return true;
    return end.difference(start).inDays < _longEventDays &&
        date.isAfter(start) &&
        date.isBefore(end);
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
      ],
    );
  }

  Widget _cell(
    BuildContext context,
    int day,
    int daysInMonth, {
    required bool isSunday,
  }) {
    final circle = 38 + extraTextHeight(context, 20);
    final height = circle + 16;
    if (day < 1 || day > daysInMonth) return SizedBox(height: height);

    final date = DateTime(focusedMonth.year, focusedMonth.month, day);
    final isToday = DateUtils.isSameDay(date, today);
    final selected = day == selectedDay;
    // 색이 같은 일정은 점 하나로 합친다.
    final dots = {
      for (final event in events)
        if (_isOn(event, date)) event.color,
    }.take(_maxDots).toList();
    // 이 날 시작하는 일정이 있으면 그 색으로 칸을 칠한다. 칠한 색은 점에서 뺀다.
    final fill = isToday
        ? UiColors.ink
        : events
              .where((e) => DateUtils.isSameDay(e.startDate, date))
              .firstOrNull
              ?.color;
    if (!isToday) dots.remove(fill);
    final hasEvent = dots.isNotEmpty || (fill != null && !isToday);
    return Semantics(
      button: true,
      selected: selected,
      label: [
        '${date.month}월 $day일',
        if (isToday) '오늘',
        if (hasEvent) '일정 있음',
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
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(circle * 0.38),
                  border: selected
                      ? Border.all(
                          color: isToday ? UiColors.blue : UiColors.ink,
                          width: 2.5,
                        )
                      : null,
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    color: fill != null
                        ? onEventColor(fill)
                        : isSunday
                        ? UiColors.sunday
                        : UiColors.ink,
                    fontSize: 15.5,
                    height: 1.2,
                    fontWeight: fill != null
                        ? FontWeight.w800
                        : FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final color in dots)
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 일정 색 [background] 위에서 더 잘 읽히는 글자색(검정 또는 흰색).
Color onEventColor(Color background) {
  final l = background.computeLuminance();
  // 명암비 (밝은 쪽 + 0.05) / (어두운 쪽 + 0.05)를 서로 견준다.
  final onInk = (l + 0.05) / (UiColors.ink.computeLuminance() + 0.05);
  return onInk > 1.05 / (l + 0.05) ? UiColors.ink : Colors.white;
}
