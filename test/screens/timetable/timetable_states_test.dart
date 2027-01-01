// 시간표 탭의 상태별 안내: 방학, 쉬는 날, 못 불러옴, 불러오는 중.

import 'dart:async';

import 'package:daejin_app/screens/timetable/timetable_screen.dart';
import 'package:daejin_app/screens/timetable/widgets/course_block.dart';
import 'package:daejin_app/screens/timetable/widgets/timetable_grid.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:daejin_app/services/fakes/fake_course_catalog_service.dart';
import 'package:daejin_app/services/my_timetable_service.dart';
import 'package:daejin_app/services/session_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _course = CourseCatalogItem(
  seq: 1,
  courseCode: '900101',
  section: '01',
  courseName: '가상자료구조',
  courseType: '전필',
  credit: 3,
  targetGrade: '',
  professor: '김가상',
  rawSchedule: '월10:00-11:15,수10:00-11:15',
  room: '가상관 101',
  isClosed: false,
  capacity: 0,
  waitlistCount: 0,
  enrollmentRatio: '',
);

class _FakeMyTimetable implements MyTimetableServiceBase {
  _FakeMyTimetable(this.answer);
  final Future<MyTimetableResponse> Function() answer;
  int calls = 0;

  @override
  Future<MyTimetableResponse> fetchMyTimetable({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) {
    calls++;
    return answer();
  }
}

Future<MyTimetableResponse> _one() async =>
    const MyTimetableResponse(courses: [_course]);

Future<void> _pump(
  WidgetTester tester,
  _FakeMyTimetable service, {
  required DateTime now,
}) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: TimetableScreen(
        jsessionId: 'j',
        wmonid: 'w',
        userId2: 'u',
        courseCatalogService: FakeCourseCatalogService(),
        myTimetableService: service,
        now: () => now,
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    SessionCache.clear();
  });
  tearDown(SessionCache.clear);

  testWidgets('방학에도 지금 시각 줄이 나오고, 위쪽에 안내 글은 없다', (tester) async {
    SessionCache.breakCourses = const [];
    await _pump(
      tester,
      _FakeMyTimetable(_one),
      now: DateTime(2026, 12, 30, 11),
    );
    expect(find.textContaining('방학'), findsNothing);
    // 버튼 이름은 화면에 적지 않고 읽어 주기용으로만 남긴다.
    for (final name in ['알림', '만들기', '저장 목록']) {
      expect(find.text(name), findsNothing);
    }
    for (final name in ['수업 알림 꺼짐', '시간표 만들기', '저장한 시간표']) {
      expect(find.bySemanticsLabel(name), findsOneWidget);
    }
    expect(find.text('오늘'), findsNothing);
    expect(find.byKey(const ValueKey('timetable-now-line')), findsOneWidget);
    expect(find.text('11:00'), findsOneWidget);
    expect(find.byType(TimetableGrid), findsOneWidget);
  });

  for (final (label, hour, minute) in [
    ('저녁', 20, 30),
    ('늦은 밤', 23, 10),
    ('이른 아침', 7, 20),
  ]) {
    testWidgets('$label에는 밀지 않아도 지금 시각 줄이 시간표 끝에 보인다', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        _FakeMyTimetable(
          () async => MyTimetableResponse(
            courses: [
              _course,
              for (final raw in ['수10:00-11:15', '목18:00-19:15'])
                CourseCatalogItem(
                  seq: 1,
                  courseCode: raw,
                  section: '01',
                  courseName: '과목',
                  courseType: '전필',
                  credit: 3,
                  targetGrade: '',
                  professor: '',
                  rawSchedule: raw,
                  room: '',
                  isClosed: false,
                  capacity: 0,
                  waitlistCount: 0,
                  enrollmentRatio: '',
                ),
            ],
          ),
        ),
        now: DateTime(2026, 11, 3, hour, minute),
      );
      final pinned = find.descendant(
        of: find.byKey(const ValueKey('timetable-now-pinned')),
        matching: find.text('$hour:$minute'),
      );
      expect(pinned, findsOneWidget);
      final grid = tester.getRect(find.byType(TimetableGrid));
      final tag = tester.getRect(pinned);
      expect(grid.top <= tag.top && tag.bottom <= grid.bottom, isTrue);
      // 격자에 있는 시각이면 그곳까지 밀었을 때 제자리의 줄로 바뀐다.
      if (hour == 20) {
        await tester.drag(find.byType(TimetableGrid), const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(pinned, findsNothing);
        expect(find.text("20:30"), findsOneWidget);
        expect(
          tester.getRect(find.text('20:30')).bottom,
          lessThan(grid.bottom),
        );
      }
      semantics.dispose();
    });
  }

  testWidgets('다른 학기를 보면 지금 시각 줄이 없다', (tester) async {
    await _pump(tester, _FakeMyTimetable(_one), now: DateTime(2026, 11, 3, 11));
    expect(find.text('11:00'), findsOneWidget);
    await tester.tap(find.textContaining('26년 2학기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('2026년 1학기').last);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('11:00'), findsNothing);
    expect(find.byKey(const ValueKey('timetable-now-pinned')), findsNothing);
  });

  testWidgets('학기 중에도 늘 한 주를 보여 주고, 전환 버튼은 없다', (tester) async {
    await _pump(tester, _FakeMyTimetable(_one), now: DateTime(2026, 11, 7, 11));
    expect(find.text('오늘'), findsNothing);
    expect(find.text('한 주'), findsNothing);
    for (final day in ['월', '화', '수', '목', '금']) {
      expect(find.text(day), findsOneWidget);
    }
  });

  testWidgets('못 불러오면 다시 시도할 수 있고, 되면 시간표가 나온다', (tester) async {
    var fail = true;
    final service = _FakeMyTimetable(
      () => fail ? Future.error(const MyTimetableServerException('x')) : _one(),
    );
    await _pump(tester, service, now: DateTime(2026, 11, 3, 11));
    expect(find.text('내 시간표를 불러오지 못했어요.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('다시 시도'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('내 시간표를 불러오지 못했어요.'), findsNothing);
    expect(find.byType(TimetableGrid), findsOneWidget);
  });

  testWidgets('저녁 수업이 화면 아래에 있으면 몇 시까지인지 알리고, 누르면 끝까지 보인다', (tester) async {
    Future<MyTimetableResponse> two(String last) async => MyTimetableResponse(
      courses: [
        _course,
        CourseCatalogItem(
          seq: 2,
          courseCode: 'L',
          section: '01',
          courseName: '저녁 수업',
          courseType: '전선',
          credit: 3,
          targetGrade: '',
          professor: '',
          rawSchedule: last,
          room: '가상관 102',
          isClosed: false,
          capacity: 0,
          waitlistCount: 0,
          enrollmentRatio: '',
        ),
      ],
    );
    Rect block() => tester.getRect(find.byType(CourseBlock).last);
    double gridBottom() => tester.getRect(find.byType(TimetableGrid)).bottom;

    // 저녁 6시 45분까지면 내리지 않아도 다 보인다.
    await _pump(
      tester,
      _FakeMyTimetable(() => two('월15:30-18:45')),
      now: DateTime(2026, 11, 3, 11),
    );
    expect(block().bottom, lessThanOrEqualTo(gridBottom() - 20));

    await tester.pumpWidget(const SizedBox());
    SessionCache.clear();
    await _pump(
      tester,
      _FakeMyTimetable(() => two('월19:00-21:50')),
      now: DateTime(2026, 11, 3, 11),
    );
    // 늦은 수업은 안내 버튼 없이 밀어서 본다.
    expect(find.textContaining('까지 수업이'), findsNothing);
    await tester.drag(find.byType(TimetableGrid), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(block().bottom, lessThanOrEqualTo(gridBottom() - 20));
  });

  testWidgets('불러오는 중에는 시간표가 없다고 하지 않는다', (tester) async {
    final hang = Completer<MyTimetableResponse>();
    await _pump(
      tester,
      _FakeMyTimetable(() => hang.future),
      now: DateTime(2026, 11, 3, 11),
    );
    expect(find.text('시간표를 불러오는 중이에요'), findsOneWidget);
    expect(find.text('시간표 만들기'), findsNothing);
    hang.complete(const MyTimetableResponse(courses: [_course]));
    await tester.pump(const Duration(seconds: 1));
  });
}
