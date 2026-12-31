// 저장한 시간표를 "먼저 보기"로 정하면 시간표를 열 때 바로 보이는지, 개설과목을
// 못 받아도 격자에서 누른 과목이 보이는지 확인한다.
import 'package:daejin_app/screens/timetable/models/planned_course.dart';
import 'package:daejin_app/screens/timetable/models/saved_timetable.dart';
import 'package:daejin_app/screens/timetable/saved_timetables_screen.dart';
import 'package:daejin_app/screens/timetable/services/saved_timetable_storage.dart';
import 'package:daejin_app/screens/timetable/timetable_screen.dart';
import 'package:daejin_app/screens/timetable/widgets/course_block.dart';
import 'package:daejin_app/screens/timetable/widgets/course_result_tile.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:daejin_app/services/my_timetable_service.dart';
import 'package:daejin_app/services/session_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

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

class _BrokenCatalog implements CourseCatalogServiceBase {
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
  }) async => throw const CourseCatalogNetworkException('연결 실패');
}

class _Mine implements MyTimetableServiceBase {
  @override
  Future<MyTimetableResponse> fetchMyTimetable({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) async => MyTimetableResponse(courses: [_course('학교과목')]);
}

SavedTimetable _saved(String id, int semester) => SavedTimetable(
  id: id,
  name: '시간표$id',
  year: 2026,
  semester: semester,
  savedAt: DateTime(2026, 9, 1),
  courses: [PlannedCourse.fromCatalogItem(_course('저장과목$id'))],
);

void _setPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _openTimetable(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      home: TimetableScreen(
        jsessionId: 'j',
        wmonid: 'w',
        userId2: 'u',
        courseCatalogService: _BrokenCatalog(),
        myTimetableService: _Mine(),
        now: () => DateTime(2026, 10, 26, 9),
      ),
    ),
  );
  await _settle(tester);
}

List<String> _shown(WidgetTester tester) => [
  for (final b in tester.widgetList<CourseBlock>(find.byType(CourseBlock)))
    b.layout.course.courseName,
];

void main() {
  setUp(() {
    SessionCache.clear();
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('먼저 보기로 정한 시간표가 열 때 보이고, 끄거나 지우면 학교 시간표로 돌아온다', (tester) async {
    _setPhone(tester);
    final storage = SavedTimetableStorage();
    await storage.save(_saved('1', 2));
    await _openTimetable(tester);
    expect(_shown(tester), ['학교과목']);

    await tester.pumpWidget(
      MaterialApp(home: SavedTimetablesScreen(storage: storage)),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('preferred-1')));
    await _settle(tester);
    await _openTimetable(tester);
    expect(_shown(tester), ['저장과목1']);

    await storage.delete('1');
    await _openTimetable(tester);
    expect(_shown(tester), ['학교과목']);
  });

  testWidgets('다른 학기 시간표를 먼저 보기로 정해 두었으면 이번 학기는 학교 시간표다', (tester) async {
    _setPhone(tester);
    final storage = SavedTimetableStorage();
    await storage.save(_saved('1', 1));
    await storage.setPreferredId('1');
    await _openTimetable(tester);
    expect(_shown(tester), ['학교과목']);
  });

  testWidgets('개설과목을 못 받아도 격자에서 누른 과목은 펼쳐 보인다', (tester) async {
    _setPhone(tester);
    await _openTimetable(tester);
    await tester.tap(find.byKey(const ValueKey('timetable-edit')));
    await _settle(tester);
    await tester.tap(find.byType(CourseBlock));
    await _settle(tester);
    expect(find.byType(CourseResultTile), findsOneWidget);
    // 그 아래로 내리면 못 받은 이유와 다시 시도가 있다.
    await tester.drag(find.byType(CourseResultTile), const Offset(0, -400));
    await _settle(tester);
    expect(find.text('다시 시도'), findsOneWidget);
  });

  testWidgets('저장한 시간표는 삭제를 누르고 확인해야 지워진다', (tester) async {
    _setPhone(tester);
    final storage = SavedTimetableStorage();
    await storage.save(_saved('1', 2));
    await tester.pumpWidget(
      MaterialApp(home: SavedTimetablesScreen(storage: storage)),
    );
    await _settle(tester);

    // 길게 눌러도 말없이 지워지지 않는다.
    await tester.longPress(find.text('시간표1'));
    await _settle(tester);
    expect(find.text('시간표1'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('saved-delete-1')));
    await _settle(tester);
    expect(find.text('저장한 시간표를 삭제할까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await _settle(tester);
    expect(await storage.loadAll(), hasLength(1));

    await tester.tap(find.byKey(const ValueKey('saved-delete-1')));
    await _settle(tester);
    await tester.tap(find.text('삭제').last);
    await _settle(tester);
    expect(await storage.loadAll(), isEmpty);
    expect(find.text('아직 저장한 시간표가 없어요.'), findsOneWidget);
  });
}
