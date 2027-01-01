// 방학·계절학기에 홈이 지난 학기 수업을 보여 주지 않는지, 강의시간 알림이
// 방학에 쉬고 개강하면 다시 예약되는지 확인한다. 기간은 학교 학사일정의
// "겨울방학"(2026.12.21~2027.02.28)·"겨울 계절학기"(2026.12.21~2027.01.12)를 쓴다.

import 'package:daejin_app/screens/home_screen.dart';
import 'package:daejin_app/screens/timetable/services/class_reminder_settings.dart';
import 'package:daejin_app/services/academic_schedule_service.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:daejin_app/services/fakes/fake_cafeteria_menu_service.dart';
import 'package:daejin_app/services/fakes/fake_student_info_service.dart';
import 'package:daejin_app/services/my_timetable_service.dart';
import 'package:daejin_app/services/notification_service.dart';
import 'package:daejin_app/services/session_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

CourseCatalogItem _course(String name, String schedule) => CourseCatalogItem(
  seq: 1,
  courseCode: name,
  section: '01',
  courseName: name,
  courseType: '전선',
  credit: 3,
  targetGrade: '',
  professor: '김가상',
  rawSchedule: schedule,
  room: '가상관 101',
  isClosed: false,
  capacity: 0,
  waitlistCount: 0,
  enrollmentRatio: '',
);

/// 학기 번호(1·2·11·22)마다 다른 과목을 주고, 어느 학기를 물었는지 적어 둔다.
class _Timetable implements MyTimetableServiceBase {
  _Timetable({
    this.seasonal = const [],
    this.failSeasonal = false,
    this.empty = false,
    this.failures = 0,
  });

  final List<CourseCatalogItem> seasonal;
  final bool failSeasonal;
  final bool empty;

  /// 처음 몇 번을 실패할지.
  int failures;
  final requested = <String>[];

  @override
  Future<MyTimetableResponse> fetchMyTimetable({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) async {
    requested.add('$year$semester');
    if (failures-- > 0) throw const MyTimetableServerException('x');
    if (empty) return const MyTimetableResponse(courses: []);
    if (semester > 2) {
      if (failSeasonal) throw const MyTimetableServerException('x');
      return MyTimetableResponse(courses: seasonal);
    }
    return MyTimetableResponse(
      courses: [_course('정규과목', '수10:00-11:30,목10:00-11:30,월10:00-11:30')],
    );
  }
}

class _Schedule implements AcademicScheduleServiceBase {
  _Schedule({this.fail = false});

  final bool fail;

  @override
  Future<List<AcademicScheduleItem>> fetchMonth(
    int year,
    int month, {
    bool forceRefresh = false,
  }) async {
    if (fail) throw const AcademicScheduleException('x');
    final first = DateTime(year, month);
    final last = DateTime(year, month + 1, 0);
    return [
      for (final (start, end, title) in [
        (DateTime(2026, 6, 22), DateTime(2026, 8, 31), '여름방학'),
        (DateTime(2026, 6, 22), DateTime(2026, 7, 13), '여름 계절학기'),
        (DateTime(2026, 11, 11), DateTime(2026, 11, 11), '대체공휴일'),
        (DateTime(2026, 11, 17), DateTime(2026, 11, 19), '겨울 계절학기 수강 신청'),
        (DateTime(2026, 12, 14), DateTime(2026, 12, 19), '기말시험'),
        (DateTime(2026, 12, 21), DateTime(2027, 1, 12), '겨울 계절학기'),
        (DateTime(2026, 12, 21), DateTime(2027, 2, 28), '겨울방학'),
        (DateTime(2027, 1, 12), DateTime(2027, 1, 14), '겨울 계절학기 성적 입력'),
      ])
        if (!start.isAfter(last) && !end.isBefore(first))
          AcademicScheduleItem(start: start, end: end, title: title),
    ];
  }
}

class _Notifications implements NotificationService {
  final calls = <String>[];
  final at = <DateTime>[];

  @override
  Future<void> cancelAllClassReminders() async => calls.add('cancelAll');

  @override
  Future<void> scheduleClassReminder({
    required String eventId,
    required String title,
    required String body,
    required DateTime at,
  }) async {
    calls.add(title);
    this.at.add(at);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(
  WidgetTester tester,
  DateTime now, {
  _Timetable? timetable,
  bool failSchedule = false,
  _Notifications? notifications,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SessionCache.clear();
  await tester.pumpWidget(
    MaterialApp(
      home: HomeScreen(
        key: UniqueKey(),
        jsessionId: 'j',
        wmonid: 'w',
        userId2: 'u',
        myTimetableService: timetable ?? _Timetable(),
        studentInfoService: FakeStudentInfoService(),
        cafeteriaMenuService: FakeCafeteriaMenuService(),
        scheduleService: _Schedule(fail: failSchedule),
        notificationService: notifications ?? _Notifications(),
        now: () => now,
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  final wed = DateTime(2026, 12, 23, 9); // 방학이면서 계절학기 기간

  testWidgets('계절학기를 안 들으면 방학 문구를 보여 주고 2학기 수업은 안 보인다', (tester) async {
    await _pump(tester, wed);

    expect(find.text('겨울방학 남은 날'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('일 남았어요')), findsOneWidget);
    expect(find.text('겨울 계절학기 성적 입력'), findsOneWidget);
    expect(find.text('20일 뒤부터'), findsOneWidget);
    expect(find.textContaining('오늘 점심'), findsNothing);
    expect(find.textContaining('정규과목'), findsNothing);
    expect(SessionCache.breakCourses, isEmpty);
  });

  testWidgets('계절학기를 들으면 실제 계절학기 수업을 보여 준다', (tester) async {
    final timetable = _Timetable(seasonal: [_course('계절과목', '수10:00-12:00')]);
    await _pump(tester, wed, timetable: timetable);

    expect(find.text('계절학기 첫 수업 1시간 뒤 시작'), findsOneWidget);
    expect(find.textContaining('계절과목'), findsOneWidget);
    expect(find.textContaining('정규과목'), findsNothing);
    expect(timetable.requested, ['202622']);
  });

  testWidgets('계절학기가 끝나면 듣던 학생도 방학 문구를 보고, 시간표를 묻지 않는다', (tester) async {
    final timetable = _Timetable(seasonal: [_course('계절과목', '수10:00-12:00')]);
    await _pump(tester, DateTime(2027, 1, 13, 9), timetable: timetable);

    expect(find.bySemanticsLabel(RegExp('일 남았어요')), findsOneWidget);
    expect(timetable.requested, isEmpty);
  });

  testWidgets('새해에도 겨울 계절학기는 시작한 해(2026)로 묻는다', (tester) async {
    final timetable = _Timetable(seasonal: [_course('계절과목', '수10:00-12:00')]);
    await _pump(tester, DateTime(2027, 1, 6, 9), timetable: timetable);

    expect(timetable.requested, ['202622']);
  });

  testWidgets('여름 계절학기는 11로 묻는다', (tester) async {
    final timetable = _Timetable();
    await _pump(tester, DateTime(2026, 7, 1, 9), timetable: timetable);

    expect(timetable.requested, ['202611']);
    expect(find.text('여름방학 남은 날'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('일 남았어요')), findsOneWidget);
  });

  testWidgets('2월에는 다음 학기 시간표가 있어도 방학이다', (tester) async {
    await _pump(tester, DateTime(2027, 2, 3, 9));

    expect(find.bySemanticsLabel(RegExp('일 남았어요')), findsOneWidget);
    expect(find.textContaining('정규과목'), findsNothing);
  });

  testWidgets('학기 중과 수강 신청 기간에는 전처럼 수업을 보여 준다', (tester) async {
    await _pump(tester, DateTime(2026, 11, 18, 9));

    expect(find.text('첫 수업 1시간 뒤 시작'), findsOneWidget);
    expect(find.textContaining('정규과목'), findsOneWidget);
    expect(find.textContaining('계절학기, '), findsNothing);
    expect(SessionCache.breakCourses, isNull);
  });

  testWidgets('공휴일에는 수업이 있는 요일이어도 쉰다고 하고 다음 수업을 알려 준다', (tester) async {
    await _pump(tester, DateTime(2026, 11, 11, 9)); // 수요일

    expect(find.text('오늘은 휴일(대체공휴일)이에요. 다음 수업은'), findsOneWidget);
    expect(find.text('내일 10시'), findsOneWidget);
    expect(find.textContaining('뒤 시작'), findsNothing);

    // 전날에는 공휴일에 걸린 수업을 건너뛴다.
    await _pump(tester, DateTime(2026, 11, 10, 9));
    expect(find.text('목요일 10시'), findsOneWidget);
  });

  testWidgets('과목이 하나도 없으면 시간표가 비었다고 알려 준다', (tester) async {
    await _pump(
      tester,
      DateTime(2026, 11, 18, 9),
      timetable: _Timetable(empty: true),
    );
    expect(find.text('수강신청한 과목이 없어요'), findsOneWidget);
    expect(find.text('시간표 보기'), findsOneWidget);
  });

  testWidgets('시간표를 못 받으면 버튼으로 한 번 더 묻는다', (tester) async {
    final timetable = _Timetable(failures: 1);
    await _pump(tester, DateTime(2026, 11, 18, 9), timetable: timetable);
    expect(find.text('시간표를 못 불러왔어요'), findsOneWidget);
    expect(timetable.requested, hasLength(1));

    await tester.tap(find.text('다시 불러오기'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(timetable.requested, hasLength(2));
    expect(find.text('첫 수업 1시간 뒤 시작'), findsOneWidget);
  });

  testWidgets('종강 직전에는 방학에 있는 다음 수업을 알려 주지 않는다', (tester) async {
    await _pump(tester, DateTime(2026, 12, 18, 9)); // 금요일, 다음 수업은 월요일

    expect(find.text('겨울방학까지 남은 날'), findsOneWidget);
    expect(find.text('3일', findRichText: true), findsOneWidget);
    expect(find.text('12월 21일에 시작해요'), findsOneWidget);
    expect(find.textContaining('정규과목'), findsNothing);
  });

  testWidgets('학사일정을 못 받으면 전처럼 학기 시간표를 보여 준다', (tester) async {
    await _pump(tester, wed, failSchedule: true);

    expect(find.textContaining('정규과목'), findsOneWidget);
  });

  testWidgets('계절학기 시간표를 못 받으면 방학이라고도 2학기 수업이라고도 하지 않는다', (tester) async {
    await _pump(tester, wed, timetable: _Timetable(failSeasonal: true));

    expect(find.text('시간표를 못 불러왔어요'), findsOneWidget);
    expect(find.text('겨울방학 남은 날'), findsNothing);
    expect(find.textContaining('정규과목'), findsNothing);
  });

  testWidgets('강의시간 알림은 방학에 지우고, 개강하면 다시 켜지 않아도 예약한다', (tester) async {
    await ClassReminderSettings().setEnabled(true);

    final inBreak = _Notifications();
    await _pump(tester, wed, notifications: inBreak);
    expect(inBreak.calls, ['cancelAll']);

    final after = _Notifications();
    await _pump(tester, DateTime(2027, 3, 3, 9), notifications: after);
    expect(after.calls.first, 'cancelAll');
    expect(after.calls.skip(1).toSet(), {'정규과목 수업 10분 전'});
    expect(after.at.first, DateTime(2027, 3, 3, 9, 50));
  });

  testWidgets('종강 전에 앱을 닫아도 방학에는 울리지 않게 예약한다', (tester) async {
    await ClassReminderSettings().setEnabled(true);
    final notifications = _Notifications();
    await _pump(
      tester,
      DateTime(2026, 12, 14, 9),
      notifications: notifications,
    );
    // 겨울방학은 12월 21일부터.
    expect(notifications.at, [
      DateTime(2026, 12, 14, 9, 50),
      DateTime(2026, 12, 16, 9, 50),
      DateTime(2026, 12, 17, 9, 50),
    ]);
  });

  testWidgets('2월에 앱을 열면 새 학기 첫 수업부터 미리 예약한다', (tester) async {
    await ClassReminderSettings().setEnabled(true);
    final timetable = _Timetable();
    final notifications = _Notifications();
    await _pump(
      tester,
      DateTime(2027, 2, 15, 9),
      timetable: timetable,
      notifications: notifications,
    );
    expect(timetable.requested, ['20271']);
    expect(notifications.at.first, DateTime(2027, 3, 1, 9, 50));
  });

  testWidgets('계절학기 수업이 있으면 그 수업으로 알림을 바꾸고, 꺼 두었으면 건드리지 않는다', (tester) async {
    final off = _Notifications();
    await _pump(tester, wed, notifications: off);
    expect(off.calls, isEmpty);

    await ClassReminderSettings().setEnabled(true);
    final on = _Notifications();
    await _pump(
      tester,
      wed,
      timetable: _Timetable(seasonal: [_course('계절과목', '수10:00-12:00')]),
      notifications: on,
    );
    expect(on.calls.skip(1).toSet(), {'계절과목 수업 10분 전'});
    // 계절학기는 1월 12일까지라 그 뒤 수요일에는 울리지 않는다.
    expect(on.at, [
      DateTime(2026, 12, 23, 9, 50),
      DateTime(2026, 12, 30, 9, 50),
      DateTime(2027, 1, 6, 9, 50),
    ]);
  });
}
