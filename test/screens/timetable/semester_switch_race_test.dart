// 학기를 빠르게 바꿀 때, 늦게 도착한 이전 학기 응답이 지금 보는 학기의 시간표를
// 덮어쓰지 않는지 확인한다.
import 'dart:async';

import 'package:daejin_app/screens/timetable/models/saved_timetable.dart';
import 'package:daejin_app/screens/timetable/services/saved_timetable_storage.dart';
import 'package:daejin_app/screens/timetable/timetable_screen.dart';
import 'package:daejin_app/screens/timetable/widgets/course_block.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:daejin_app/services/my_timetable_service.dart';
import 'package:daejin_app/services/session_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CourseCatalogItem _course(String name) => CourseCatalogItem(
  seq: 1,
  courseCode: name,
  section: '01',
  courseName: name,
  courseType: '전필',
  credit: 3,
  targetGrade: '',
  professor: '김가상',
  rawSchedule: '월10:00-11:15',
  room: '가상관 101',
  isClosed: false,
  capacity: 0,
  waitlistCount: 0,
  enrollmentRatio: '',
);

class _FakeStorage implements SavedTimetableStorage {
  @override
  Future<List<SavedTimetable>> loadAll() async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [slow]에 있는 학기만 완료를 테스트가 정하고, 나머지는 바로 답한다.
class _FakeCatalog implements CourseCatalogServiceBase {
  final slow = <String, Completer<List<CourseCatalogItem>>>{};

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
  }) =>
      slow['$year-$semester']?.future ??
      Future.value([_course('개설$year-$semester')]);
}

class _FakeMyTimetable implements MyTimetableServiceBase {
  final slow = <String, Completer<MyTimetableResponse>>{};
  final requested = <String>[];

  @override
  Future<MyTimetableResponse> fetchMyTimetable({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) {
    requested.add('$year-$semester');
    return slow['$year-$semester']?.future ??
        Future.value(
          MyTimetableResponse(courses: [_course('내과목$year-$semester')]),
        );
  }
}

Future<void> _pump(
  WidgetTester tester,
  _FakeCatalog catalog,
  _FakeMyTimetable mine,
) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: TimetableScreen(
        jsessionId: 'j',
        wmonid: 'w',
        userId2: 'u',
        courseCatalogService: catalog,
        myTimetableService: mine,
        savedTimetableStorage: _FakeStorage(),
        now: () => DateTime(2026, 10, 26, 9),
      ),
    ),
  );
  await _settle(tester);
}

/// 불러오는 표시가 계속 돌 수 있어 pumpAndSettle 대신 정해진 시간만 흘린다.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _switchTo(WidgetTester tester, String from, String to) async {
  await tester.tap(find.text(from));
  await _settle(tester);
  await tester.tap(find.text(to).last);
  await _settle(tester);
}

List<String> _shown(WidgetTester tester) => [
  for (final b in tester.widgetList<CourseBlock>(find.byType(CourseBlock)))
    b.layout.course.courseName,
];

void main() {
  setUp(SessionCache.clear);

  testWidgets('늦게 온 이전 학기의 내 시간표는 버린다', (tester) async {
    final mine = _FakeMyTimetable();
    final late = mine.slow['2026-1'] = Completer();
    await _pump(tester, _FakeCatalog(), mine);

    await _switchTo(tester, '2026년 2학기', '2026년 1학기');
    await _switchTo(tester, '2026년 1학기', '2025년 2학기');
    expect(_shown(tester), ['내과목2025-2']);

    late.complete(MyTimetableResponse(courses: [_course('내과목2026-1')]));
    await _settle(tester);

    expect(find.text('2025년 2학기'), findsOneWidget);
    expect(_shown(tester), ['내과목2025-2']);
  });

  testWidgets('다른 학기를 봐도 캠퍼스맵의 "오늘 수업"은 이번 학기 그대로다', (tester) async {
    await _pump(tester, _FakeCatalog(), _FakeMyTimetable());
    await _switchTo(tester, '2026년 2학기', '2026년 1학기');
    expect(_shown(tester), ['내과목2026-1']);
    expect(SessionCache.currentCourses.map((c) => c.courseName), ['내과목2026-2']);
  });

  testWidgets('늦게 온 이전 학기의 실패는 지금 학기에 안내하지 않는다', (tester) async {
    final mine = _FakeMyTimetable();
    final late = mine.slow['2026-1'] = Completer();
    await _pump(tester, _FakeCatalog(), mine);

    await _switchTo(tester, '2026년 2학기', '2026년 1학기');
    await _switchTo(tester, '2026년 1학기', '2025년 2학기');
    late.completeError(const MyTimetableNetworkException('연결 실패'));
    await _settle(tester);

    expect(find.text('내 시간표를 불러오지 못했어요.'), findsNothing);
    expect(_shown(tester), ['내과목2025-2']);
  });

  testWidgets('늦게 온 이전 학기의 개설과목은 버리고 "안 나왔어요"도 띄우지 않는다', (tester) async {
    final catalog = _FakeCatalog();
    final late = catalog.slow['2026-1'] = Completer();
    final mine = _FakeMyTimetable();
    await _pump(tester, catalog, mine);

    await _switchTo(tester, '2026년 2학기', '2026년 1학기');
    await _switchTo(tester, '2026년 1학기', '2025년 2학기');
    late.complete([]);
    await _settle(tester);

    expect(find.text('아직 시간표가 나오지 않았어요'), findsNothing);
    expect(_shown(tester), ['내과목2025-2']);
    expect(mine.requested, ['2026-2', '2025-2']);

    await tester.tap(find.byKey(const ValueKey('timetable-edit')));
    await _settle(tester);
    expect(find.text('개설2025-2'), findsOneWidget);
  });
}
