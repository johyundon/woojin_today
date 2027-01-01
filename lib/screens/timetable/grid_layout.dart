import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../services/class_schedule_parser.dart';
import '../../utils/text_scale.dart';
import 'models/planned_course.dart';

/// 그리드에 보여주는 시간 범위(8시~22시, 필터 패널의 시간 슬라이더 범위와 동일).
const int gridStartHour = 8;
const int gridEndHour = 22;

/// 그리드 한 시간(60분) 칸의 높이(px). 1시간 15분 수업에 과목명 두 줄과 강의실
/// 두 줄이 들어가는 높이.
const double gridHourRowHeight = 60;

/// 글자 크기에 맞춘 한 시간 칸의 높이. 요일 칸 폭은 못 늘려서 글자가 커지면
/// 과목명이 더 여러 줄로 접히므로, 글자보다 조금 더 많이 늘린다.
double gridHourRowHeightOf(BuildContext context) =>
    gridHourRowHeight + extraTextHeight(context, 75);

/// 과목 블록 글자(12, 줄 높이 1.4) 한 줄이 휴대폰 글자 크기에서 차지하는 높이.
double blockLineHeight(BuildContext context) => 12 * 1.4 * textGrowth(context);

/// 그리드에 늘 표시하는 요일(월~금 — Figma 디자인에 토/일 열이 없다). 토/일
/// 수업이 있는 시간표는 [gridWeekdaysFor]로 열을 늘린다.
const List<Weekday> gridWeekdays = [
  Weekday.mon,
  Weekday.tue,
  Weekday.wed,
  Weekday.thu,
  Weekday.fri,
];

/// [gridWeekdays] 안에서의 인덱스(0~4). 토/일이면 null.
int? gridColumnIndexOf(Weekday day) {
  final index = gridWeekdays.indexOf(day);
  return index < 0 ? null : index;
}

/// [courses]를 모두 보여 주는 데 필요한 요일. 보통은 월~금이고, 토요일 수업이
/// 있으면 토까지, 일요일 수업이 있으면 일까지 늘어난다.
List<Weekday> gridWeekdaysFor(Iterable<PlannedCourse> courses) {
  var last = Weekday.fri.index;
  for (final course in courses) {
    for (final slot in parseRawSchedule(course.rawSchedule)) {
      if (slot.day.index > last) last = slot.day.index;
    }
  }
  return Weekday.values.sublist(0, last + 1);
}

/// 요일·시각이 없어 격자에 그릴 자리가 없는 과목(온라인 강의 등).
List<PlannedCourse> coursesWithoutTime(List<PlannedCourse> courses) => [
  for (final course in courses)
    if (parseRawSchedule(course.rawSchedule).isEmpty) course,
];

/// 그리드에 그릴 과목 블록 하나(한 요일에서 연속된 교시를 하나로 합친 범위).
class CourseBlockLayout {
  const CourseBlockLayout({
    required this.course,
    required this.day,
    required this.startMinutes,
    required this.endMinutes,
  });

  final PlannedCourse course;
  final Weekday day;

  /// 00:00부터의 분.
  final int startMinutes;
  final int endMinutes;
}

/// [courses]의 `rawSchedule`을 파싱해(`parseRawSchedule`,
/// class_schedule_parser.dart) 그리드에 그릴 블록 목록을 만든다. 원문에
/// 이미 요일별 시작~종료 시각이 그대로 들어있어(예: "월09:30-11:30"),
/// 교시 병합 같은 추가 가공 없이 슬롯 하나당 블록 하나로 그린다. [weekdays]에
/// 없는 요일의 슬롯은 그릴 열이 없어 제외한다.
List<CourseBlockLayout> buildBlockLayouts(
  List<PlannedCourse> courses, {
  List<Weekday> weekdays = gridWeekdays,
}) {
  final layouts = <CourseBlockLayout>[];

  for (final course in courses) {
    for (final slot in parseRawSchedule(course.rawSchedule)) {
      if (!weekdays.contains(slot.day)) continue;
      layouts.add(
        CourseBlockLayout(
          course: course,
          day: slot.day,
          startMinutes: slot.startMinutes,
          endMinutes: slot.endMinutes,
        ),
      );
    }
  }

  return layouts;
}

/// 격자 맨 아래의 빈 틈. 끝을 흐려도 마지막 수업이 가려지지 않게 한다.
const double gridEndGap = 22;

/// 첫 수업부터 마지막 수업까지 [viewport] 높이에 다 들어가게 조금 줄인 한 시간
/// 칸의 높이. 글자가 잘릴 만큼 줄여야 하면 줄이지 않는다(내려서 본다).
double fittedHourRowHeight(
  BuildContext context,
  List<PlannedCourse> courses,
  double viewport,
) {
  final base = gridHourRowHeightOf(context);
  final layouts = buildBlockLayouts(courses, weekdays: Weekday.values);
  if (layouts.isEmpty) return base;
  final first = layouts.map((l) => l.startMinutes).reduce(math.min) ~/ 60;
  final end = layouts.map((l) => l.endMinutes).reduce(math.max) / 60;
  final fit = (viewport - gridEndGap) / (end - first);
  return fit >= base * 0.85 ? math.min(base, fit) : base;
}
