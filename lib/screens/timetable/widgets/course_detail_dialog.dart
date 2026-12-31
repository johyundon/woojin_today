import 'package:flutter/material.dart';

import '../../../services/course_catalog_service.dart';
import '../../campus_map/models/campus_rooms.dart';
import '../../campus_map/models/room_building.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/credit_format.dart';
import '../../../widgets/pressable.dart';
import '../timetable_colors.dart';

/// 과목 상세 팝업(v7 디자인 25). "닫기"(파랑) / "강의계획서 보기"(회색 바탕) 두 버튼.
/// [onShowOnMap]을 주면 강의실 줄 아래에 건물마다 "지도에서 보기"를 붙인다.
///
/// 원본 디자인(상태 6)의 "학과" 행은 개설학과([CourseCatalogItem.department])가
/// 있을 때만 보여준다. 내 시간표에서 불러온 과목에만 있고, 개설과목 검색 결과나
/// 예전에 저장한 시간표에는 없다 — 없는 데이터를 지어내지 않기 위함.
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

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              course.courseName,
              style: const TextStyle(
                color: AppColors.textStrong,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.54,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${course.courseCode}-${course.section}',
              style: const TextStyle(
                color: AppColors.textSub,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            _Row('교수', course.professor),
            _Row('과목 종류', course.courseType),
            if (course.department case final department?
                when department.isNotEmpty)
              _Row('학과', department),
            _Row('학점', formatCredit(course.credit)),
            _Row('학년', gradeLabel(course.targetGrade)),
            _Row('시간', course.rawSchedule),
            _Row('강의실', course.room),
            if (onShowOnMap case final show?)
              for (final name in buildingsForRooms(course.room))
                _MapLink(buildingName: name, onTap: () => show(name)),
            _Row('담은 학생', enrollmentLabel(course)),
            _Row('참고 사항', course.note ?? '-'),
            const SizedBox(height: 13),
            _DialogButton(
              label: '닫기',
              background: AppColors.blue,
              textStyle: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
              onTap: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 8),
            _DialogButton(
              label: '강의계획서 보기',
              background: AppColors.fill,
              textStyle: const TextStyle(
                color: AppColors.blueText,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
              onTap: onViewSyllabus,
            ),
          ],
        ),
      ),
    );
  }
}

/// 강의실 줄 아래 오른쪽의 파란 "📍 건물 지도에서 보기" 작은 버튼.
class _MapLink extends StatelessWidget {
  const _MapLink({required this.buildingName, required this.onTap});

  final String buildingName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Pressable(
        pressedScale: 0.96,
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
          decoration: BoxDecoration(
            color: AppColors.blueSoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_on_rounded,
                color: AppColors.blue,
                size: 15,
              ),
              const SizedBox(width: 3),
              Text(
                '$buildingName 지도에서 보기',
                style: const TextStyle(
                  color: AppColors.blueText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 팝업 아래 큰 버튼(높이 52, 모서리 16).
class _DialogButton extends StatelessWidget {
  const _DialogButton({
    required this.label,
    required this.background,
    required this.textStyle,
    required this.onTap,
  });

  final String label;
  final Color background;
  final TextStyle textStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      pressedScale: 0.97,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(label, style: textStyle),
      ),
    );
  }
}

/// 표 한 줄: 왼쪽 이름(12/600 회색) · 오른쪽 값(12/700 진한 글자), 아래 옅은 줄.
class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: TimetableColors.detailRowLine),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSub,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppColors.textStrong,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
