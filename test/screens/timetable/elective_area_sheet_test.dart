// "시간표 만들기" 시트를 열면 교양 영역 목록을 받아 과목 칸에 "교선 1영역"처럼
// 보여 주는지, 같은 학기엔 다시 받지 않는지 확인한다(2026-12-10). 개설과목
// 자료의 이수구분은 그냥 "교선"이라 영역은 강의계획서 영역 목록에서 온다.
import 'package:daejin_app/screens/timetable/models/saved_timetable.dart';
import 'package:daejin_app/screens/timetable/services/saved_timetable_storage.dart';
import 'package:daejin_app/screens/timetable/timetable_screen.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:daejin_app/services/my_timetable_service.dart';
import 'package:daejin_app/services/session_cache.dart';
import 'package:daejin_app/services/syllabus_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Storage implements SavedTimetableStorage {
  @override
  Future<List<SavedTimetable>> loadAll() async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MyTimetable implements MyTimetableServiceBase {
  @override
  Future<MyTimetableResponse> fetchMyTimetable({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) async => const MyTimetableResponse(courses: []);
}

CourseCatalogItem _elective(String code, String name) => CourseCatalogItem(
  seq: 1,
  courseCode: code,
  section: '01',
  courseName: name,
  courseType: '교선',
  credit: 2,
  targetGrade: '1',
  professor: '김가상',
  rawSchedule: '월09:30-11:30',
  room: '가상관 101',
  isClosed: false,
  capacity: 40,
  waitlistCount: 10,
  enrollmentRatio: '',
);

class _Catalog implements CourseCatalogServiceBase {
  @override
  Future<List<CourseCatalogItem>> fetchCourseCatalog({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    String icKwa = '%',
    String? icKwa1,
    String? userId,
    bool forceRefresh = false,
  }) async => [
    _elective('900101', '가상글쓰기'),
    _elective('900201', '가상경제'),
  ];
}

class _Syllabus implements SyllabusServiceBase {
  int areaCalls = 0;

  @override
  Future<Map<String, String>> fetchElectiveAreas({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) async {
    areaCalls++;
    return {'900101-01': '1', '900201-01': 'A'};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(SessionCache.clear);

  testWidgets('시트를 열면 교선 과목 칸에 영역이 보이고, 다시 열어도 또 받지 않는다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final syllabus = _Syllabus();

    await tester.pumpWidget(
      MaterialApp(
        home: TimetableScreen(
          jsessionId: 'j',
          wmonid: 'w',
          userId2: 'u',
          courseCatalogService: _Catalog(),
          myTimetableService: _MyTimetable(),
          savedTimetableStorage: _Storage(),
          syllabusService: syllabus,
          now: () => DateTime(2026, 10, 26, 9),
        ),
      ),
    );
    await tester.pumpAndSettle();
    tester.takeException(); // 첫 프레임(실측 전) 일시 오버플로우는 기존 동작.
    expect(syllabus.areaCalls, 0); // 시트를 열기 전엔 학교에 묻지 않는다.

    await tester.tap(find.byKey(const ValueKey('timetable-create')));
    await tester.pumpAndSettle();

    expect(syllabus.areaCalls, 1);
    expect(find.text('김가상 · 2학점 · 교선 1영역'), findsOneWidget);

    // 닫았다 다시 열어도 같은 학기라 또 받지 않는다.
    await tester.tap(find.byKey(const ValueKey('timetable-edit-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('timetable-create')));
    await tester.pumpAndSettle();
    expect(syllabus.areaCalls, 1);
  });
}
