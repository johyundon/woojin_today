// 시간표 만들기 검색 필터에서 교양 영역을 고르면 그 영역 교선 과목이
// 나오는지 확인한다. 학교 개설과목 자료의 이수구분은 그냥 "교선"이라
// 거기서 "1영역"을 찾던 예전 방식은 영역을 하나도 못 찾았다(2026-12-10).
// 영역은 강의계획서 영역 목록으로 만든 "과목코드-분반 → 영역" 짝으로 판단한다.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:daejin_app/screens/timetable/course_filters.dart';
import 'package:daejin_app/services/course_catalog_service.dart';

CourseCatalogItem _fromFixture(Map<String, dynamic> j) => CourseCatalogItem(
  seq: 1,
  courseCode: j['courseCode'] as String,
  section: j['section'] as String,
  courseName: j['courseName'] as String,
  courseType: j['courseType'] as String,
  credit: (j['credit'] as num).toDouble(),
  targetGrade: j['targetGrade'] as String,
  professor: '',
  rawSchedule: j['rawSchedule'] as String,
  room: '',
  isClosed: false,
  capacity: 0,
  waitlistCount: 0,
  enrollmentRatio: '',
);

void main() {
  final fixture = jsonDecode(
    File('test/screens/timetable/fixtures/ai_catalog_2026_2.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;
  final electives = (fixture['all'] as List<dynamic>)
      .cast<Map<String, dynamic>>()
      .where((j) => j['courseType'] == '교선')
      .map(_fromFixture)
      .toList();
  String key(CourseCatalogItem c) => '${c.courseCode}-${c.section}';

  test('실제 개설과목의 교선 이수구분엔 영역 글자가 없다', () {
    expect(electives, isNotEmpty);
    expect(electives.map((c) => c.courseType).toSet(), {'교선'});
  });

  test('1영역을 고르면 영역 목록에서 1영역인 교선 과목만 나온다', () {
    final first = electives[0];
    final second = electives[1];
    final filters = CourseFilters(areas: {'1'})
      ..areaByCourse = {key(first): '1', key(second): '2'};

    expect(filters.matches(first), isTrue);
    expect(filters.matches(second), isFalse);
  });

  test('필터를 풀어도 영역 짝은 남는다', () {
    final filters = CourseFilters(areas: {'1'})
      ..areaByCourse = {key(electives[0]): '1'};
    filters.clear();
    expect(filters.areas, isEmpty);
    expect(filters.areaByCourse, {key(electives[0]): '1'});
  });
}
