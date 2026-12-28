import 'package:flutter/material.dart';

import '../../../theme/sky_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/pressable.dart';
import '../models/calendar_event.dart';

/// "일정" 화면의 월간 달력("맑은 하늘"). 날짜에 동그라미만 그려 어느 날에 일정이
/// 있는지 보여주고, 일정 이름은 달력 아래 목록에서 보여준다.
///
/// 오늘은 파란 동그라미, 가장 가까운 일정의 날([dueDate])은 빨간 동그라미, 다른
/// 일정이 있는 날은 흰 동그라미다. 고른 날([selectedDay])에는 남색 테두리를 두른다.
class CalendarCircleGrid extends StatelessWidget {
  const CalendarCircleGrid({
    required this.focusedMonth,
    required this.events,
    required this.selectedDay,
    required this.today,
    required this.onDaySelected,
    this.dueDate,
    super.key,
  });

  final DateTime focusedMonth;

  /// 보고 있는 달과 겹치는 일정 전체.
  final List<CalendarEvent> events;

  /// 눌러서 고른 날짜(일). 고르지 않았거나 다른 달을 보고 있으면 null.
  final int? selectedDay;

  /// "오늘" 기준 날짜(테스트에서 고정할 수 있게 주입받는다).
  final DateTime today;

  final DateTime? dueDate;
  final ValueChanged<int> onDaySelected;

  /// 이보다 긴 일정(방학 등)은 달력이 온통 동그라미가 되지 않게 시작하는 날과
  /// 끝나는 날에만 표시한다.
  static const int _longEventDays = 7;

  bool _hasEvent(DateTime date) => events.any((event) {
    final start = DateUtils.dateOnly(event.startDate);
    final end = DateUtils.dateOnly(event.endDate);
    if (date == start || date == end) return true;
    return end.difference(start).inDays < _longEventDays &&
        date.isAfter(start) &&
        date.isBefore(end);
  });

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
                    color: i == 0 ? SkyColors.sunday : SkyColors.sub,
                    fontSize: 14,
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
    final circle = 36 + extraTextHeight(context, 20);
    final height = circle + 14;
    if (day < 1 || day > daysInMonth) return SizedBox(height: height);

    final date = DateTime(focusedMonth.year, focusedMonth.month, day);
    final due = dueDate;
    final isToday = DateUtils.isSameDay(date, today);
    final isDue = due != null && DateUtils.isSameDay(date, due);
    final hasEvent = _hasEvent(date);
    final fill = isToday
        ? SkyColors.blue
        : isDue
        ? SkyColors.red
        : hasEvent
        ? Colors.white
        : Colors.transparent;
    return Semantics(
      button: true,
      selected: day == selectedDay,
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
          alignment: Alignment.center,
          // 동그라미 밖을 눌러도 되도록 칸 전체에 투명 바탕을 깐다.
          color: Colors.transparent,
          child: Container(
            // 고른 날의 테두리가 색 동그라미와 붙지 않게 사이를 띄운다.
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: day == selectedDay ? SkyColors.navy : Colors.transparent,
                width: 2,
              ),
            ),
            child: Container(
              width: circle,
              height: circle,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
              child: Text(
                '$day',
                style: TextStyle(
                  color: isToday || isDue
                      ? Colors.white
                      : isSunday
                      ? SkyColors.sunday
                      : SkyColors.navy,
                  fontSize: 17,
                  height: 1.2,
                  fontWeight: isToday || isDue || hasEvent
                      ? FontWeight.w700
                      : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
