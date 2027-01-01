import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/pressable.dart';
import '../models/calendar_event.dart';
import 'calendar_colors.dart';

/// 캘린더를 아래로 끌어 펼쳤을 때의 월간 격자. 날짜 숫자 아래에 일정 제목을 색
/// 막대로 그리고, 여러 날에 걸친 일정은 한 주 안에서 막대 하나로 잇는다(주가
/// 바뀌면 다음 줄에서 새 막대로 이어 그린다). 한 주에 막대는 최대 [maxLanes]줄
/// (칸 높이가 모자라면 그보다 적게)이고, 못 그린 일정은 그 날짜 칸 아래에 "+N"으로
/// 남은 개수만 보여 준다.
///
/// 날짜 고르기 시트들이 같이 쓰는 [CalendarMonthGrid]의 모양을 바꾸지 않으려고
/// 따로 만든 위젯이다.
class CalendarExpandedGrid extends StatelessWidget {
  const CalendarExpandedGrid({
    required this.focusedMonth,
    required this.events,
    required this.selectedDay,
    required this.today,
    required this.onDaySelected,
    this.onEventTap,
    this.fitWeeksToContent = false,
    super.key,
  });

  final DateTime focusedMonth;

  /// 보고 있는 달과 겹치는 일정 전체.
  final List<CalendarEvent> events;

  /// focusedMonth 안에서 선택된 날짜(일). 다른 달을 보고 있으면 null.
  final int? selectedDay;

  /// "오늘" 기준 날짜(테스트에서 고정할 수 있게 주입받는다).
  final DateTime today;

  final ValueChanged<int> onDaySelected;

  /// 일정 막대를 눌렀을 때. 그 일정과, 막대에서 손가락이 닿은 칸의 날짜(일)를
  /// 알린다. null이면 막대는 누름을 받지 않고 아래 날짜 칸이 받는다.
  final void Function(CalendarEvent event, int day)? onEventTap;

  /// true면 주 줄 높이를 그 주에 실제로 있는 막대 줄 수에 맞춘다(일정이 없는
  /// 주는 날짜 숫자 높이만). 이때 격자는 부모 높이를 채우지 않고 내용만큼만
  /// 차지한다. false면 주 줄들이 부모 높이를 똑같이 나눠 갖는다.
  final bool fitWeeksToContent;

  /// [fitWeeksToContent]일 때 날짜 숫자 아래(막대 뒤) 여백.
  static const double _fitBottomGap = 10;

  /// 한 주에 그리는 막대 줄 수의 최대값.
  static const int maxLanes = 3;

  // 아래 높이들은 보통 글자 크기일 때 값이고, 글자를 키우면 [_sizes]가 늘린다.
  static const double _numberHeight = 28;
  // 막대: 시안(Figma 2242-14759)처럼 낮은 알약 모양을 거의 붙여 쌓는다(2026-11-15).
  static const double _barHeight = 16;
  static const double _barGap = 1;
  static const double _moreHeight = 14;

  /// 글자 크기에 맞춘 날짜 숫자 줄·날짜 상자·막대·"+N" 높이.
  static _Sizes _sizes(BuildContext context) => (
    number: _numberHeight + extraTextHeight(context, 17),
    box: 24 + extraTextHeight(context, 17),
    bar: _barHeight + extraTextHeight(context, 12),
    more: _moreHeight + extraTextHeight(context, 14),
  );

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(
      focusedMonth.year,
      focusedMonth.month + 1,
      0,
    ).day;
    // DateTime.weekday는 월=1~일=7이라, 일요일 시작 격자의 앞 빈칸 수는 % 7.
    final leadingBlanks =
        DateTime(focusedMonth.year, focusedMonth.month, 1).weekday % 7;
    final weekCount = ((leadingBlanks + daysInMonth) / 7).ceil();
    final sizes = _sizes(context);

    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < weekdayLabelsSunFirst.length; i++)
              Expanded(
                child: Center(
                  child: Text(
                    weekdayLabelsSunFirst[i],
                    style: TextStyle(
                      // 시안: 일요일만 빨강, 토요일은 다른 요일처럼 회색.
                      color: i == 0
                          ? CalendarColors.weekendRed
                          : AppColors.textSub,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (fitWeeksToContent)
          for (var week = 0; week < weekCount; week++)
            _fittedWeek(
              sizes,
              firstDay: week * 7 - leadingBlanks + 1,
              daysInMonth: daysInMonth,
            )
        else
          Expanded(
            child: Column(
              children: [
                for (var week = 0; week < weekCount; week++)
                  Expanded(
                    child: _buildWeek(
                      sizes,
                      firstDay: week * 7 - leadingBlanks + 1,
                      daysInMonth: daysInMonth,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  /// 내용에 맞춘 높이의 주 줄: 날짜 숫자 + 쓰인 막대 줄(최대 [maxLanes]) +
  /// 못 그린 일정이 있으면 "+N" 자리 + 아래 여백.
  Widget _fittedWeek(
    _Sizes sizes, {
    required int firstDay,
    required int daysInMonth,
  }) {
    final segments = _layoutWeek(firstDay, daysInMonth);
    final usedLanes = segments.isEmpty
        ? 0
        : math.min(maxLanes, segments.map((s) => s.lane).reduce(math.max) + 1);
    final hasMore = segments.any((s) => s.lane >= maxLanes);
    return SizedBox(
      height:
          sizes.number +
          usedLanes * (sizes.bar + _barGap) +
          (hasMore ? sizes.more : 0) +
          _fitBottomGap,
      child: _buildWeek(
        sizes,
        firstDay: firstDay,
        daysInMonth: daysInMonth,
        segments: segments,
        fixedLanes: usedLanes,
      ),
    );
  }

  /// 한 주 줄. [firstDay]는 이 줄 맨 왼쪽(일요일) 칸의 일(달 밖이면 0 이하이거나
  /// [daysInMonth]보다 크다).
  /// [fixedLanes]를 주면 칸 높이로 계산하지 않고 그 줄 수만큼 막대를 그린다.
  Widget _buildWeek(
    _Sizes sizes, {
    required int firstDay,
    required int daysInMonth,
    List<_WeekSegment>? segments,
    int? fixedLanes,
  }) {
    final weekSegments = segments ?? _layoutWeek(firstDay, daysInMonth);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidth = constraints.maxWidth / 7;
        // 칸 높이에 들어가는 만큼만(최대 maxLanes줄) 막대를 그린다.
        final room =
            constraints.maxHeight - sizes.number - sizes.more + _barGap;
        final lanes =
            fixedLanes ??
            math.min(
              maxLanes,
              math.max(0, (room / (sizes.bar + _barGap)).floor()),
            );
        final hiddenPerColumn = List.filled(7, 0);
        for (final s in weekSegments) {
          if (s.lane < lanes) continue;
          for (var col = s.startCol; col <= s.endCol; col++) {
            hiddenPerColumn[col]++;
          }
        }

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _buildCell(
                      sizes,
                      day: firstDay + col,
                      daysInMonth: daysInMonth,
                      prevMonthDays: DateTime(
                        focusedMonth.year,
                        focusedMonth.month,
                        0,
                      ).day,
                      hidden: hiddenPerColumn[col],
                      moreTop: sizes.number + lanes * (sizes.bar + _barGap),
                    ),
                  ),
              ],
            ),
            // 막대를 누르면 그 일정과 누른 칸의 날짜를 알리고, 막대 밖(날짜
            // 숫자·빈 곳)을 누르면 날짜 칸이 받는다.
            IgnorePointer(
              ignoring: onEventTap == null,
              child: Stack(
                children: [
                  for (final s in weekSegments)
                    if (s.lane < lanes)
                      Positioned(
                        top: sizes.number + s.lane * (sizes.bar + _barGap),
                        left:
                            s.startCol * columnWidth +
                            (s.continuesBefore ? 0 : 1),
                        width:
                            (s.endCol - s.startCol + 1) * columnWidth -
                            (s.continuesBefore ? 0 : 1) -
                            (s.continuesAfter ? 0 : 1),
                        height: sizes.bar,
                        child: onEventTap == null
                            ? _EventBar(segment: s)
                            : _tappableBar(
                                s,
                                firstDay: firstDay,
                                columnWidth: columnWidth,
                              ),
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// 누를 수 있는 막대. 손가락이 닿은 위치로 어느 날짜 칸인지 계산해 함께 알린다
  /// (여러 날 막대의 가운데를 누르면 그날을 고르게).
  Widget _tappableBar(
    _WeekSegment s, {
    required int firstDay,
    required double columnWidth,
  }) {
    var tapX = 0.0;
    final leftInset = s.continuesBefore ? 0.0 : 1.0;
    return Listener(
      onPointerDown: (e) => tapX = e.localPosition.dx,
      child: Pressable(
        onTap: () {
          final col = (s.startCol + ((tapX + leftInset) / columnWidth).floor())
              .clamp(s.startCol, s.endCol);
          onEventTap!(s.event, firstDay + col);
        },
        pressedScale: 0.96,
        child: _EventBar(segment: s),
      ),
    );
  }

  Widget _buildCell(
    _Sizes sizes, {
    required int day,
    required int daysInMonth,
    required int prevMonthDays,
    required int hidden,
    required double moreTop,
  }) {
    // 앞뒤 달 날짜는 시안처럼 연한 회색 숫자만 보이고 누르지 않는다.
    if (day < 1 || day > daysInMonth) {
      final shown = day < 1 ? prevMonthDays + day : day - daysInMonth;
      return Align(
        alignment: Alignment.topCenter,
        child: Container(
          height: sizes.box,
          margin: const EdgeInsets.only(top: 2),
          alignment: Alignment.center,
          child: Text(
            '$shown',
            style: TextStyle(
              color: AppColors.textMuted.withValues(alpha: 0.55),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }
    final selected = day == selectedDay;
    final isToday =
        today.year == focusedMonth.year &&
        today.month == focusedMonth.month &&
        today.day == day;

    return Pressable(
      onTap: () => onDaySelected(day),
      pressedScale: 0.94,
      child: Container(
        // 투명 바탕이라도 칸 전체가 눌리도록 색을 깐다.
        color: Colors.transparent,
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Container(
                  width: sizes.box,
                  height: sizes.box,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: selected ? AppColors.blue : Colors.transparent,
                    border: !selected && isToday
                        ? Border.all(color: AppColors.blue, width: 1.5)
                        : null,
                  ),
                  child: Text(
                    '$day',
                    style: TextStyle(
                      // 시안: 날짜 숫자는 작은 회색 보통 굵기.
                      color: selected
                          ? Colors.white
                          : isToday
                          ? AppColors.blueText
                          : AppColors.textSub,
                      fontSize: 12,
                      fontWeight: selected || isToday
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
            if (hidden > 0)
              Positioned(
                top: moreTop,
                left: 0,
                right: 0,
                height: sizes.more,
                child: Center(
                  child: Text(
                    '+$hidden',
                    style: const TextStyle(
                      color: AppColors.textSub,
                      // 사용자 요청으로 11 → 9.5(2026-11-15).
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 이 주에 걸친 일정을 칸 범위로 자르고, 겹치지 않게 막대 줄(lane)을 정한다.
  /// 먼저 시작하는 일정, 같은 날 시작이면 긴 일정이 위 줄을 차지한다.
  List<_WeekSegment> _layoutWeek(int firstDay, int daysInMonth) {
    final firstVisible = math.max(1, firstDay);
    final lastVisible = math.min(daysInMonth, firstDay + 6);
    if (firstVisible > lastVisible) return const [];
    final rangeStart = _date(firstVisible);
    final rangeEnd = _date(lastVisible);

    final sorted =
        events.where((e) {
          return !_dateOnly(e.endDate).isBefore(rangeStart) &&
              !_dateOnly(e.startDate).isAfter(rangeEnd);
        }).toList()..sort((a, b) {
          final byStart = _dateOnly(a.startDate)
              .compareTo(_dateOnly(b.startDate));
          if (byStart != 0) return byStart;
          final aDays = _dateOnly(a.endDate).difference(_dateOnly(a.startDate));
          final bDays = _dateOnly(b.endDate).difference(_dateOnly(b.startDate));
          final byLength = bDays.compareTo(aDays);
          if (byLength != 0) return byLength;
          return a.title.compareTo(b.title);
        });

    final laneEnds = <int>[]; // 줄마다 마지막으로 차지한 칸.
    final segments = <_WeekSegment>[];
    for (final event in sorted) {
      final start = _dateOnly(event.startDate);
      final end = _dateOnly(event.endDate);
      final clippedStart = start.isBefore(rangeStart) ? rangeStart : start;
      final clippedEnd = end.isAfter(rangeEnd) ? rangeEnd : end;
      final startCol = clippedStart.day - firstDay;
      final endCol = clippedEnd.day - firstDay;
      var lane = laneEnds.indexWhere((last) => last < startCol);
      if (lane == -1) {
        lane = laneEnds.length;
        laneEnds.add(endCol);
      } else {
        laneEnds[lane] = endCol;
      }
      segments.add(
        _WeekSegment(
          event: event,
          startCol: startCol,
          endCol: endCol,
          lane: lane,
          continuesBefore: start.isBefore(clippedStart),
          continuesAfter: end.isAfter(clippedEnd),
        ),
      );
    }
    return segments;
  }

  DateTime _date(int day) =>
      DateTime(focusedMonth.year, focusedMonth.month, day);
}

typedef _Sizes = ({double number, double box, double bar, double more});

class _WeekSegment {
  const _WeekSegment({
    required this.event,
    required this.startCol,
    required this.endCol,
    required this.lane,
    required this.continuesBefore,
    required this.continuesAfter,
  });

  final CalendarEvent event;
  final int startCol;
  final int endCol;
  final int lane;

  /// 이 주(또는 이 달) 앞에서 이어져 온 일정이면 왼쪽 모서리를 각지게 붙인다.
  final bool continuesBefore;

  /// 다음 주(또는 다음 달)로 이어지면 오른쪽 모서리를 각지게 붙인다.
  final bool continuesAfter;
}

/// 일정 색 막대. 제목이 길면 끝을 "…"로 자른다.
class _EventBar extends StatelessWidget {
  const _EventBar({required this.segment});

  final _WeekSegment segment;

  @override
  Widget build(BuildContext context) {
    // 양끝이 완전히 둥근 알약 모양(시안). 앞뒤 주로 이어지는 쪽만 각지게 붙인다.
    const radius = Radius.circular(8);
    return Container(
      // 글자를 키우면 짧은 제목이 "…"로 줄지 않게 양옆 여백을 줄인다.
      padding: EdgeInsets.symmetric(
        horizontal: textGrowth(context) > 1 ? 3 : 6,
      ),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        // 막대는 일정 색을 흰색에 섞은 파스텔 톤으로 칠하고, 글자는 같은 색을
        // 진하게 해서 읽히게 한다(사용자 요청, 2026-11-15). 일정 카드 띠·점은
        // 원래 색 그대로라 같은 일정끼리 색 계열이 맞는다.
        color: Color.lerp(segment.event.color, Colors.white, 0.6),
        borderRadius: BorderRadius.horizontal(
          left: segment.continuesBefore ? Radius.zero : radius,
          right: segment.continuesAfter ? Radius.zero : radius,
        ),
      ),
      child: Text(
        segment.event.title,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Color.lerp(segment.event.color, Colors.black, 0.45),
          fontSize: 10,
          height: 1.2,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
