import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../services/course_catalog_service.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/course_type_name.dart';
import '../../../utils/credit_format.dart';
import '../../../utils/time_format.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/word_text.dart';
import '../../campus_map/models/campus_rooms.dart';
import '../../campus_map/models/room_building.dart';
import '../course_filters.dart';

/// 담은 인원을 "14명 / 정원 15명"처럼. 정원을 모르면 "-".
String enrollmentLabel(CourseCatalogItem course) => course.capacity > 0
    ? '${course.waitlistCount}명 / 정원 ${course.capacity}명'
    : '-';

/// 학년을 "3학년"처럼(학교 데이터는 숫자 하나). 이미 "3학년"이면 그대로,
/// 모르면 "-".
String gradeLabel(String targetGrade) {
  final g = targetGrade.trim();
  if (g.isEmpty) return '-';
  return RegExp(r'^\d$').hasMatch(g) ? '$g학년' : g;
}

/// 시간표에서 수업을 누르면 아래에서 올라오는 수업 정보 창(사용자 결정 2026-12-31).
/// 시각과 강의실을 먼저 보여 주고, [onShowOnMap]을 주면 건물마다 지도 버튼을
/// 붙인다. 학교가 주지 않은 값의 줄은 숨긴다.
class CourseDetailDialog extends StatelessWidget {
  const CourseDetailDialog({
    super.key,
    required this.course,
    required this.onViewSyllabus,
    this.onShowOnMap,
  });

  final CourseCatalogItem course;
  final VoidCallback onViewSyllabus;

  /// 강의실 건물을 지도에서 보기. 건물 이름을 넘긴다. null이면 버튼이 없다.
  final ValueChanged<String>? onShowOnMap;

  /// 강의실 글자(시간대마다 다르면 `/`로 나뉨)에서 찾은 지도 건물 이름(겹치면 한 번).
  static List<String> buildingsForRooms(String room) {
    final names = <String>[];
    for (final part in room.split('/')) {
      final building = buildingForRoom(part.trim());
      if (building != null && !names.contains(building.name)) {
        names.add(building.name);
      }
    }
    return names;
  }

  /// 강의실 글자에서 [building] 건물에 있는 강의실 번호(앱 강의실 표 표기).
  /// 지도 건물 시트에서 이 강의실을 맨 위에 보여 줄 때 쓴다. 표에 없는
  /// 번호는 빠진다.
  static Set<String> roomCodesInBuilding(String room, String building) => {
    for (final part in room.split('/'))
      if (roomByCode(part.trim()) case final found?
          when found.building == building)
        found.code,
  };

  /// 시각과 강의실이 같은 요일끼리 묶는다: ("월요일, 수요일", 시각, 강의실).
  List<({String days, String time, String room})> get _meetings {
    final days = <({String time, String room}), List<String>>{};
    for (final slot in parseRawSchedule(course.rawSchedule)) {
      final key = (
        time: koreanTimeRange(slot.startMinutes, slot.endMinutes),
        room: roomAtTime(
          course.room,
          course.rawSchedule,
          day: slot.day,
          startMinutes: slot.startMinutes,
          endMinutes: slot.endMinutes,
        ),
      );
      (days[key] ??= []).add('${weekdayLabelsMonFirst[slot.day.index]}요일');
    }
    return [
      for (final MapEntry(:key, :value) in days.entries)
        (days: value.join(', '), time: key.time, room: key.room),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final meetings = _meetings;
    final professor = course.professor.trim();
    final note = course.note?.trim() ?? '';
    final show = onShowOnMap;
    final buildings = show == null
        ? const <String>[]
        : buildingsForRooms(course.room);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: WordText(course.courseName, style: _nameStyle),
                  ),
                ),
                AppBarButton(
                  icon: Icons.close_rounded,
                  label: '닫기',
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 가장 궁금한 언제, 어디서를 먼저 크게 보여 준다.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              decoration: appCardBox(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (meetings.isEmpty) ...[
                    Text(
                      looksOnline(course.room) ? '온라인 수업이에요' : '정해진 수업 시간이 없어요',
                      style: _mainStyle,
                    ),
                    if (course.room.trim().isNotEmpty &&
                        !looksOnline(course.room))
                      Text(course.room.trim(), style: _subStyle),
                  ],
                  for (final (i, m) in meetings.indexed) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Text(m.days, style: _subStyle),
                    Text(m.time, style: _mainStyle),
                    if (m.room.isNotEmpty)
                      Text('강의실 ${m.room}', style: _roomStyle),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final name in buildings) ...[
              _SheetButton(
                label: '$name 지도에서 보기',
                icon: Icons.location_on_rounded,
                filled: true,
                onTap: () => show!(name),
              ),
              const SizedBox(height: 8),
            ],
            _SheetButton(
              label: '강의계획서 보기',
              filled: false,
              onTap: onViewSyllabus,
            ),
            const SizedBox(height: 14),
            if (professor.isNotEmpty) _Row('교수님', professor),
            if (course.courseType.trim().isNotEmpty)
              _Row('과목 종류', courseTypeName(course.courseType)),
            _Row('학점', '${formatCredit(course.credit)}학점'),
            if (course.targetGrade.trim().isNotEmpty)
              _Row('학년', gradeLabel(course.targetGrade)),
            if (course.department?.trim() case final department?
                when department.isNotEmpty)
              _Row('학과', department),
            if (course.capacity > 0) _Row('담은 학생', enrollmentLabel(course)),
            _Row('과목 코드', '${course.courseCode}-${course.section}'),
            if (note.isNotEmpty) _Row('참고 사항', note),
          ],
        ),
      ),
    );
  }
}

const _nameStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 21,
  fontWeight: FontWeight.w700,
  letterSpacing: -0.6,
  height: 1.35,
);
const _mainStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 18,
  fontWeight: FontWeight.w700,
  letterSpacing: -0.4,
  height: 1.4,
);
const _subStyle = TextStyle(
  color: UiColors.sub,
  fontSize: 14,
  fontWeight: FontWeight.w600,
  height: 1.45,
);
const _roomStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 15,
  fontWeight: FontWeight.w600,
  height: 1.45,
);

/// 창의 큰 버튼. 지도 보기는 검게 채우고, 강의계획서는 회색.
class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.label,
    required this.filled,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool filled;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = filled ? Colors.white : UiColors.ink;
    return Pressable(
      pressedScale: 0.97,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: filled
            ? colorBox(UiColors.dark, radius: 16)
            : quietBox(radius: 16),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon case final icon?) ...[
                Icon(icon, color: color, size: 19),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 표 한 줄: 왼쪽 이름, 오른쪽 값.
class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _subStyle),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: _subStyle.copyWith(color: UiColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}
