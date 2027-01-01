import 'package:flutter/material.dart';

import '../../../services/course_catalog_service.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/ui_colors.dart';
import '../../../services/class_schedule_parser.dart';
import '../../../utils/course_type_name.dart';
import '../../../utils/text_scale.dart';
import '../../../utils/time_format.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/app_card.dart';
import '../../../utils/credit_format.dart';
import '../../../widgets/pressable.dart';
import '../timetable_colors.dart';
import 'course_detail_dialog.dart' show CourseDetailDialog, enrollmentLabel;

/// 학교가 준 시간 글자("화10:45-12:00,목10:45-12:00")를 읽기 쉽게 바꾼다
/// ("화목 10:45~12:00"). 못 읽는 글자는 그대로 돌려준다.
String scheduleLabel(String rawSchedule) {
  final days = <(int, int), String>{};
  for (final slot in parseRawSchedule(rawSchedule)) {
    final time = (slot.startMinutes, slot.endMinutes);
    days[time] = '${days[time] ?? ''}${weekdayLabelsMonFirst[slot.day.index]}';
  }
  if (days.isEmpty) return rawSchedule.trim();
  return [
    for (final MapEntry(key: (start, end), value: day) in days.entries)
      '$day ${timeRange(start, end)}',
  ].join(', ');
}

/// "시간표 만들기" 시트의 과목 한 줄(Figma 2272-19176, 2026-11-16).
///
/// 왼쪽에 과목명·교수·학점·영역·시간·강의실, 오른쪽에 담은 인원·경쟁률. 줄을
/// 누르면 팝업 대신 그 자리에서 펼쳐져 "담기"·"강의계획서" 버튼이 나온다.
/// [onShowOnMap]을 주면 강의실 건물마다 "강의실 위치 보기"도 나온다.
class CourseResultTile extends StatelessWidget {
  const CourseResultTile({
    super.key,
    required this.course,
    required this.expanded,
    required this.alreadyAdded,
    required this.onTap,
    required this.onAdd,
    required this.onViewSyllabus,
    this.onShowOnMap,
    this.highlighted = false,
    this.hasConflict = false,
    this.takenSemester,
    this.area,
  });

  final CourseCatalogItem course;
  final bool expanded;

  /// 이미 시간표에 담긴 과목이면 "담기" 대신 "담음"(누를 수 없음).
  final bool alreadyAdded;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final VoidCallback onViewSyllabus;

  /// 강의실 건물을 지도에서 보기. 건물 이름을 넘긴다. null이면 버튼이 없다.
  /// 예전엔 이 버튼이 열리지 않는 과목 상세 팝업에만 있어서 시간표에서
  /// 지도로 갈 길이 없었다(2026-12-10).
  final ValueChanged<String>? onShowOnMap;

  /// 시간표 격자에서 눌러 고른 과목이면 회색 바탕으로 눈에 띄게 한다
  /// (사용자 요청, 2026-11-16).
  final bool highlighted;

  /// 이미 담은 과목과 시간이 겹치는지. 겹치면 과목명 옆에 "시간 겹침" 태그를
  /// 붙이고 "담기"를 "바꿔 담기"로 쓴다(사용자 결정, 2026-12-03).
  final bool hasConflict;

  /// 이미 들은 과목이면 들은 학기(예: "2024-1"). 담을 수 없게 막고 이유를 적는다
  /// (사용자 요청, 2027-01-01).
  final String? takenSemester;

  /// "2024-1" → "2024년 1학기". 숫자가 아닌 학기(계절학기)는 그대로 붙인다.
  String get _takenText {
    final parts = takenSemester!.split('-');
    final last = parts.last;
    final term = int.tryParse(last) != null ? '$last학기' : last;
    return '${parts.first}년 $term에 들은 과목이라 담을 수 없어요.';
  }

  /// 교양선택 영역(예: "1", "A"). 개설과목 자료엔 영역이 없어서 강의계획서
  /// 영역 목록으로 따로 찾아 넘긴다. null이면 이수구분만 보인다.
  final String? area;

  /// 경쟁률(담은 인원 ÷ 정원). 정원을 모르면 null.
  String? get _competition {
    if (course.capacity <= 0) return null;
    return '${(course.waitlistCount / course.capacity).toStringAsFixed(1)}:1';
  }

  @override
  Widget build(BuildContext context) {
    final taken = takenSemester != null;
    const sub = TextStyle(
      color: AppColors.textSub,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      height: 1.4,
    );
    final competition = _competition;
    // 담은 인원은 어디서나 "21/32명"(담은 사람/정원)으로. 정원을 모르면 숨긴다.
    final enrollment = course.capacity > 0 ? enrollmentLabel(course) : null;
    // 담을 수 없는 과목에는 담은 인원과 경쟁률이 필요 없다.
    final demand = [
      if (!taken && enrollment != null) '담은 학생 $enrollment',
      if (!taken && competition != null) '경쟁률 $competition',
    ];
    // 폰이 좁거나 글자가 크면 과목명이 눌리지 않게 인원을 아래로 내린다.
    final narrow = MediaQuery.sizeOf(context).width < 350 * textGrowth(context);
    final mapBuildings = expanded && onShowOnMap != null
        ? CourseDetailDialog.buildingsForRooms(course.room)
        : const <String>[];
    return Container(
      decoration: highlighted
          ? BoxDecoration(
              color: AppColors.fill,
              borderRadius: BorderRadius.circular(12),
            )
          : const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: TimetableColors.rowLine),
              ),
            ),
      padding: highlighted
          ? const EdgeInsets.fromLTRB(12, 10, 12, 10)
          : const EdgeInsets.symmetric(vertical: 14),
      margin: highlighted ? const EdgeInsets.only(top: 8) : EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Pressable(
            pressedScale: 0.98,
            onTap: onTap,
            child: Container(
              color: Colors.transparent,
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    course.courseName,
                                    style: const TextStyle(
                                      color: AppColors.textStrong,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                                if (taken)
                                  const _TileTag(
                                    '이미 들은 과목',
                                    key: ValueKey('course-tile-taken-tag'),
                                    color: UiColors.ink,
                                  )
                                else if (hasConflict)
                                  const _TileTag(
                                    '시간 겹침',
                                    key: ValueKey('course-tile-conflict-tag'),
                                    color: UiColors.dueSoft,
                                  ),
                              ],
                            ),
                            if (taken && expanded)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Text(
                                  _takenText,
                                  style: const TextStyle(
                                    color: UiColors.dueSoft,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 1),
                            Text(
                              [
                                if (course.professor.trim().isNotEmpty)
                                  '${course.professor.trim()} 교수님',
                                '${formatCredit(course.credit)}학점',
                                '${courseTypeName(course.courseType)}'
                                    '${area == null ? '' : ' $area영역'}',
                              ].join(', '),
                              style: sub,
                            ),
                          ],
                        ),
                      ),
                      if (!narrow) ...[
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final line in demand) Text(line, style: sub),
                          ],
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      scheduleLabel(course.rawSchedule),
                      course.room.trim(),
                    ].where((s) => s.isNotEmpty).join(', '),
                    style: sub.copyWith(color: AppColors.textBody),
                  ),
                  if (narrow)
                    for (final line in demand) Text(line, style: sub),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 8),
            // 담기·강의계획서·강의실 위치 보기를 한 줄에 둔다. 건물이 여럿이라
            // 자리가 모자라면 다음 줄로 넘긴다. 줄 바꿈 상자 안에서는
            // 가운데 맞춤(alignment)을 쓰면 버튼이 한 줄 너비로 늘어나서,
            // 글자를 Row로 감싸 세로 가운데만 맞춘다.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // 들은 과목은 과목명 아래에 이유를 적고 담기 버튼을 두지 않는다.
                if (!taken)
                  Pressable(
                    key: const ValueKey('course-tile-add'),
                    enabled: !alreadyAdded,
                    pressedScale: 0.93,
                    onTap: alreadyAdded ? null : onAdd,
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: alreadyAdded
                          ? BoxDecoration(
                              color: AppColors.fillDisabled,
                              borderRadius: BorderRadius.circular(12),
                            )
                          : colorBox(UiColors.dark, radius: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            alreadyAdded
                                ? '담은 과목'
                                : hasConflict
                                ? '바꿔 담기'
                                : '담기',
                            style: TextStyle(
                              color: alreadyAdded
                                  ? AppColors.textSub
                                  : Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Pressable(
                  key: const ValueKey('course-tile-syllabus'),
                  pressedScale: 0.93,
                  onTap: onViewSyllabus,
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: quietBox(radius: 12),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '강의계획서',
                          style: TextStyle(
                            color: AppColors.textBody,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (onShowOnMap case final showOnMap?)
                  for (final building in mapBuildings)
                    Pressable(
                      key: ValueKey('course-tile-map-$building'),
                      pressedScale: 0.93,
                      onTap: () => showOnMap(building),
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
                        decoration: quietBox(radius: 12),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              color: AppColors.blue,
                              size: 16,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              // 건물이 둘 이상이면 어느 건물인지 앞에 붙인다.
                              mapBuildings.length == 1
                                  ? '강의실 위치 보기'
                                  : '$building 강의실 위치 보기',
                              style: const TextStyle(
                                color: AppColors.textBody,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 과목명 옆에 붙는 작은 표시("시간 겹침", "이미 들은 과목").
class _TileTag extends StatelessWidget {
  const _TileTag(this.label, {super.key, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(left: 6),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: UiColors.dueText,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        height: 1.4,
      ),
    ),
  );
}
