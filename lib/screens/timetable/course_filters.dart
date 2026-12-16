import 'package:flutter/material.dart' show RangeValues;

import '../../services/class_schedule_parser.dart';
import '../../services/course_catalog_service.dart';

/// 교양선택 영역 이름. 학교 강의계획서 검색 화면(`Blsn020301.jsp`)의 영역
/// 목록(제1~제C영역)을 그대로 옮겼다(2026-11-06 실제 응답 확인).
const Map<String, String> kElectiveAreaNames = {
  '1': '인간과소통',
  '2': '사회와경제',
  '3': '과학과기술',
  '4': '예술과문화',
  '5': '융합과혁신',
  '6': 'AI·디지털리터러시',
  '7': '기타(평생교육사·취업스쿨)',
  '8': '사회봉사',
  '9': '전공탐색',
  'A': '위성강의 및 인터넷',
  'B': '기타',
  'C': 'DUCC',
};

/// 강의실 문자열에 "온라인/원격/비대면/사이버" 중 하나가 들어있으면 비대면
/// 수업으로 본다.
///
/// *** 추정(비검증) ***: 강의실 칸에 이런 키워드가 실제로 들어오는지 확인된
/// 샘플이 없다 — 흔한 표기 관례 기반 추측이다. 실제 데이터로 검증 필요.
final RegExp _onlineRoomPattern = RegExp('온라인|원격|비대면|사이버');

bool looksOnline(String room) => _onlineRoomPattern.hasMatch(room);

/// 검색/필터 패널의 필터 상태.
///
/// 요일/학년/이수구분/학점/시간대는 [CourseCatalogItem]의 실제 필드를 그대로
/// 비교한다. 영역은 개설과목 자료에 없어서(이수구분이 그냥 "교선") 강의계획서
/// 영역 목록으로 만든 [areaByCourse]로 판단한다. 온라인은 전용 필드가 없어
/// ([looksOnline] 참고) 강의실 문자열에서 패턴으로 추정한다.
class CourseFilters {
  CourseFilters({
    this.day,
    this.grade,
    this.courseType,
    this.credit,
    Set<String>? areas,
    this.onlineOnly = false,
    this.timeRange = const RangeValues(8 * 60, 22 * 60),
  }) : areas = areas ?? {};

  Weekday? day;
  String? grade;
  String? courseType;
  double? credit;

  /// Figma 시안(node-id=6-33)에서 영역은 체크박스 여러 개를 동시에 켤 수
  /// 있는 다중 선택이다 — 단일값이 아니라 Set.
  Set<String> areas;

  /// "과목코드-분반" → 교양선택 영역(예: "1", "A"). 학교 자료라 필터를 풀어도
  /// ([clear]) 지우지 않는다. 아직 못 받았으면 비어 있다.
  Map<String, String> areaByCourse = const {};

  /// 고른 전공 학과 이름(학과 코드표의 이름, 예: "컴퓨터공학전공"). 전체
  /// 개설과목 자료엔 과목마다 학과가 없어서, 학교에 학과별로 따로 물어 받은
  /// [departmentCourses]로 판단한다.
  String? department;

  /// [department] 학과의 "과목코드-분반" 목록. 아직 받는 중이면 null이고,
  /// 그동안엔 아무 과목도 보여 주지 않는다.
  Set<String>? departmentCourses;

  bool onlineOnly;

  /// 00:00부터의 분 단위 범위(08:00~22:00 기본).
  RangeValues timeRange;

  bool get isDefault =>
      day == null &&
      grade == null &&
      courseType == null &&
      credit == null &&
      areas.isEmpty &&
      department == null &&
      !onlineOnly &&
      timeRange.start == 8 * 60 &&
      timeRange.end == 22 * 60;

  void clear() {
    day = null;
    grade = null;
    courseType = null;
    credit = null;
    areas = {};
    department = null;
    departmentCourses = null;
    onlineOnly = false;
    timeRange = const RangeValues(8 * 60, 22 * 60);
  }

  bool matches(CourseCatalogItem item) {
    final slots = parseRawSchedule(item.rawSchedule);

    if (day != null && !slots.any((s) => s.day == day)) {
      return false;
    }

    if (grade != null && item.targetGrade != grade) {
      return false;
    }

    if (courseType != null && item.courseType != courseType) {
      return false;
    }

    if (credit != null && item.credit != credit) {
      return false;
    }

    if (areas.isNotEmpty &&
        !areas.contains(areaByCourse['${item.courseCode}-${item.section}'])) {
      return false;
    }

    if (department != null &&
        !(departmentCourses?.contains('${item.courseCode}-${item.section}') ??
            false)) {
      return false;
    }

    if (onlineOnly && !looksOnline(item.room)) {
      return false;
    }

    final isDefaultTimeRange =
        timeRange.start == 8 * 60 && timeRange.end == 22 * 60;
    if (!isDefaultTimeRange && slots.isNotEmpty) {
      final overlapsRange = slots.any(
        (slot) =>
            slot.startMinutes < timeRange.end &&
            slot.endMinutes > timeRange.start,
      );
      if (!overlapsRange) return false;
    }

    return true;
  }

  /// 그리드 빈 셀을 탭해서 만든 [day]/[startMinutes]~[endMinutes] 범위와
  /// 겹치는 교시가 있는지. (일반 필터와 별개로 추가 적용된다.)
  static bool matchesSlot({
    required CourseCatalogItem item,
    required Weekday day,
    required int startMinutes,
    required int endMinutes,
  }) {
    final slots = parseRawSchedule(item.rawSchedule);
    return slots.any(
      (slot) =>
          slot.day == day &&
          slot.startMinutes < endMinutes &&
          slot.endMinutes > startMinutes,
    );
  }
}
