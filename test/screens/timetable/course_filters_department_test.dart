// 시간표 만들기 검색 필터에서 전공(학과)을 고르면 그 학과 과목만 나오는지
// 확인한다. 전체 개설과목 자료엔 과목마다 학과가 없어서, 학교에 학과별로
// 따로 물어 받은 "과목코드-분반" 목록으로 판단한다(사용자 요청, 2026-12-16).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:daejin_app/screens/timetable/course_filters.dart';
import 'package:daejin_app/screens/timetable/widgets/search_panel.dart';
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
  final fixture =
      jsonDecode(
            File(
              'test/screens/timetable/fixtures/ai_catalog_2026_2.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  List<CourseCatalogItem> read(String name) => (fixture[name] as List<dynamic>)
      .cast<Map<String, dynamic>>()
      .map(_fromFixture)
      .toList();
  final all = read('all');
  final dept = read('dept');
  String key(CourseCatalogItem c) => '${c.courseCode}-${c.section}';

  test('컴퓨터공학전공을 고르면 학과별 조회에 있는 과목만 남는다', () {
    final filters = CourseFilters()
      ..department = '컴퓨터공학전공'
      ..departmentCourses = {for (final c in dept) key(c)};

    final shown = all.where(filters.matches).map(key).toSet();
    expect(shown, {for (final c in dept) key(c)});
    expect(shown.length, lessThan(all.length));
  });

  test('학과 과목을 아직 못 받았으면 아무것도 보여 주지 않는다', () {
    final filters = CourseFilters()..department = '컴퓨터공학전공';
    expect(all.where(filters.matches), isEmpty);
  });

  test('필터를 풀면 전공도 풀린다', () {
    final filters = CourseFilters()
      ..department = '컴퓨터공학전공'
      ..departmentCourses = {key(dept.first)};
    expect(filters.isDefault, isFalse);
    filters.clear();
    expect(filters.department, isNull);
    expect(filters.departmentCourses, isNull);
    expect(filters.isDefault, isTrue);
  });

  testWidgets('전공 칩을 누르면 학과 목록이 뜨고, 고른 학과를 알려 준다', (tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchFilterBar(
            controller: TextEditingController(),
            onQueryChanged: (_) {},
            filters: CourseFilters(),
            filterPanelOpen: true,
            onToggleFilterPanel: () {},
            onFiltersChanged: () {},
            availableGrades: const [],
            availableCourseTypes: const [],
            availableCredits: const [],
            availableAreas: const [],
            availableDepartments: const ['컴퓨터공학전공', '사학과'],
            onDepartmentSelected: (name) => picked = name,
            pendingSlot: null,
            onClearPendingSlot: () {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('전공'));
    await tester.pumpAndSettle();
    expect(find.text('컴퓨터공학전공'), findsOneWidget);
    expect(find.text('사학과'), findsOneWidget);
    await tester.tap(find.text('사학과'));
    await tester.pumpAndSettle();
    expect(picked, '사학과');
  });
}
