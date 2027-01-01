// 시간표 화면 "강의시간 알림" 토글이 실제로 알림을 예약·취소하는지, 켜짐 상태가
// 기기에 저장돼 다시 열어도 유지되는지 확인한다.
import 'package:daejin_app/screens/graduation/graduation_credit_screen.dart';
import 'package:daejin_app/screens/timetable/models/saved_timetable.dart';
import 'package:daejin_app/screens/timetable/services/class_reminder_settings.dart';
import 'package:daejin_app/screens/timetable/services/saved_timetable_storage.dart';
import 'package:daejin_app/screens/timetable/timetable_screen.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:daejin_app/services/fakes/fake_course_catalog_service.dart';
import 'package:daejin_app/services/my_timetable_service.dart';
import 'package:daejin_app/services/notification_service.dart';
import 'package:daejin_app/services/session_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _FakeStorage implements SavedTimetableStorage {
  @override
  Future<List<SavedTimetable>> loadAll() async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMyTimetable implements MyTimetableServiceBase {
  @override
  Future<MyTimetableResponse> fetchMyTimetable({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) async => const MyTimetableResponse(courses: [_course]);
}

/// 호출을 순서대로 기록하는 가짜 알림 서비스.
class _FakeNotifications implements NotificationService {
  _FakeNotifications({this.granted = true});

  bool granted;
  final calls = <String>[];
  final scheduled = <({String title, DateTime at})>[];

  @override
  Future<bool> requestPermission() async {
    calls.add('permission');
    return granted;
  }

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<void> cancelAllClassReminders() async => calls.add('cancelAll');

  @override
  Future<void> scheduleClassReminder({
    required String eventId,
    required String title,
    required String body,
    required DateTime at,
  }) async {
    calls.add('schedule');
    scheduled.add((title: title, at: at));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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

Future<void> _pump(
  WidgetTester tester,
  _FakeNotifications notifications, {
  DateTime? now,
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
        myTimetableService: _FakeMyTimetable(),
        savedTimetableStorage: _FakeStorage(),
        notificationService: notifications,
        now: () => now ?? DateTime(2026, 10, 26, 9), // 월요일 9시
      ),
    ),
  );
  await tester.pumpAndSettle();
  tester.takeException(); // 첫 프레임(실측 전) 일시 오버플로우는 기존 동작.
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

const _bell = ValueKey('timetable-reminder');

/// 맨 위 종 버튼을 눌러 알림 창을 연다.
Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.byKey(_bell));
  await tester.pumpAndSettle();
}

/// 알림 창을 열고 스위치를 누른 뒤 닫는다.
Future<void> _tapToggle(WidgetTester tester) async {
  await _openSheet(tester);
  await tester.tap(find.byType(Switch));
  await tester.pumpAndSettle();
  await tester.tap(find.text('닫기'));
  await tester.pumpAndSettle();
}

/// 종 버튼이 켜진 모양인지.
bool _isOn(WidgetTester tester) => find
    .descendant(
      of: find.byKey(_bell),
      matching: find.byIcon(Icons.notifications_active_rounded),
    )
    .evaluate()
    .isNotEmpty;

void main() {
  setUp(() {
    SessionCache.clear();
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  _otherSemesterTests();

  testWidgets('처음에는 꺼져 있고, 아무 알림도 건드리지 않는다', (tester) async {
    final notifications = _FakeNotifications();
    await _pump(tester, notifications);

    expect(_isOn(tester), isFalse);
    expect(notifications.calls, isEmpty);
  });

  testWidgets('켜면 권한을 묻고, 요일마다 수업 10분 전 알림을 예약하고 저장한다', (tester) async {
    final notifications = _FakeNotifications();
    await _pump(tester, notifications);

    await _tapToggle(tester);

    expect(_isOn(tester), isTrue);
    expect(notifications.calls.take(2), ['permission', 'cancelAll']);
    // 다음 달 말까지 수업이 있는 날마다 한 번씩.
    expect(notifications.scheduled, hasLength(11));
    expect(notifications.scheduled.take(2).map((s) => s.at), [
      DateTime(2026, 10, 26, 9, 50), // 월 10:00 수업
      DateTime(2026, 10, 28, 9, 50), // 수 10:00 수업
    ]);
    expect(notifications.scheduled.first.title, '가상자료구조 수업 10분 전');
    expect(await ClassReminderSettings().isEnabled(), isTrue);
  });

  testWidgets('권한을 거부하면 토글은 꺼진 채로 설정을 여는 안내를 보여준다', (tester) async {
    final notifications = _FakeNotifications(granted: false);
    await _pump(tester, notifications);

    await _openSheet(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('폰 설정에서 이 앱의 알림이 막혀 있어요.'), findsOneWidget);
    expect(find.text('설정 열기'), findsOneWidget);
    expect(_isOn(tester), isFalse);
    expect(notifications.calls, ['permission']);
    expect(await ClassReminderSettings().isEnabled(), isFalse);
  });

  testWidgets('끄면 강의시간 알림을 모두 취소하고 저장한다', (tester) async {
    final notifications = _FakeNotifications();
    await _pump(tester, notifications);
    await _tapToggle(tester);
    notifications.calls.clear();

    await _tapToggle(tester);

    expect(_isOn(tester), isFalse);
    expect(notifications.calls, ['cancelAll']);
    expect(await ClassReminderSettings().isEnabled(), isFalse);
  });

  /// 방학 팝업에 [detail]만 있고 켜고 끄는 스위치가 없는지 보고 닫는다.
  Future<void> expectNotice(WidgetTester tester, String detail) async {
    await _openSheet(tester);
    expect(find.text('방학에는 수업 알림이 안 울려요'), findsOneWidget);
    expect(find.text(detail), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(find.text('방학에는 수업 알림이 안 울려요'), findsNothing);
  }

  testWidgets('방학에 꺼져 있으면 안내만 하고, 개강하면 바로 켤 수 있다', (tester) async {
    SessionCache.breakCourses = const [];
    final notifications = _FakeNotifications();
    await _pump(tester, notifications, now: DateTime(2027, 1, 4, 9));
    await expectNotice(tester, '개강하면 알림을 켤 수 있어요.');
    expect(notifications.calls, isEmpty);

    await tester.pumpWidget(const SizedBox());
    SessionCache.clear();
    await _pump(tester, notifications, now: DateTime(2027, 3, 2, 9));
    await _tapToggle(tester);
    expect(_isOn(tester), isTrue);
    expect(notifications.scheduled.first.at, DateTime(2027, 3, 3, 9, 50));
  });

  testWidgets('방학에도 켜 둔 설정은 남고 지난 학기 수업은 예약하지 않는다', (tester) async {
    SessionCache.breakCourses = const [];
    await ClassReminderSettings().setEnabled(true);
    final notifications = _FakeNotifications();
    await _pump(tester, notifications, now: DateTime(2027, 1, 4, 9));
    await expectNotice(tester, '2월에 앱을 한 번 열어 주세요.');
    expect(_isOn(tester), isTrue);
    expect(notifications.scheduled, isEmpty);
    expect(await ClassReminderSettings().isEnabled(), isTrue);
  });

  testWidgets('개강이 가까우면 언제부터 울리는지 알려 준다', (tester) async {
    SessionCache.breakCourses = const [];
    await ClassReminderSettings().setEnabled(true);
    final notifications = _FakeNotifications();
    await _pump(tester, notifications, now: DateTime(2027, 2, 10, 9));
    await expectNotice(tester, '3월 1일 월요일 9시 50분부터 울려요.');
    expect(notifications.scheduled.first.at, DateTime(2027, 3, 1, 9, 50));
  });

  testWidgets('계절학기 수업을 들으면 방학에도 켤 수 있다', (tester) async {
    SessionCache.breakCourses = const [_course];
    await _pump(tester, _FakeNotifications(), now: DateTime(2027, 1, 4, 9));
    await _tapToggle(tester);
    expect(_isOn(tester), isTrue);
  });

  testWidgets('저장된 켜짐 상태로 다시 열면 켜져 있고 불러온 시간표로 다시 예약한다', (tester) async {
    await ClassReminderSettings().setEnabled(true);
    final notifications = _FakeNotifications();
    await _pump(tester, notifications);

    // 앱을 다시 연 것과 같다: 권한을 다시 묻지 않고, 불러온 시간표로 맞춘다.
    expect(_isOn(tester), isTrue);
    expect(notifications.calls.first, 'cancelAll');
    expect(notifications.calls.skip(1).toSet(), {'schedule'});
  });
}

void _otherSemesterTests() {
  testWidgets('종을 누르면 언제 울리는지 알려 주고, 켜면 다음 알림 시각을 적는다', (tester) async {
    await _pump(tester, _FakeNotifications());
    await _openSheet(tester);
    expect(find.text('수업 10분 전에 알려드려요'), findsOneWidget);
    expect(find.text('지금은 꺼져 있어요.'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('다음 알림은 오늘 9시 50분에 울려요.'), findsOneWidget);
    expect(_isOn(tester), isTrue);
  });

  testWidgets('켜 둔 뒤 휴대폰 설정에서 막으면 꺼진 것으로 보이고, 풀면 다시 켜진다', (tester) async {
    await ClassReminderSettings().setEnabled(true);
    final notifications = _FakeNotifications(granted: false);
    await _pump(tester, notifications);
    expect(_isOn(tester), isFalse);

    notifications.granted = true;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(_isOn(tester), isTrue);
  });

  testWidgets('설정을 열어 알림을 허용하고 돌아오면 바로 켜진다', (tester) async {
    const channel = MethodChannel('flutter.baseflow.com/geolocator');
    final opened = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      opened.add(call.method);
      return true;
    });
    final notifications = _FakeNotifications(granted: false);
    await _pump(tester, notifications);
    await _openSheet(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('설정 열기'));
    await tester.pumpAndSettle();
    expect(opened, ['openAppSettings']);

    notifications.granted = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(_isOn(tester), isTrue);
    expect(await ClassReminderSettings().isEnabled(), isTrue);
  });

  testWidgets('학점을 누르면 졸업 학점 화면이 열린다', (tester) async {
    await _pump(tester, _FakeNotifications());
    await tester.tap(find.text('이번 학기 3학점'));
    // 학점 화면은 불러오는 표시가 계속 돌아 끝까지 기다리지 않는다.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(GraduationCreditScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('다른 학기로 바꾸면 알림 스위치가 없고, 이번 학기 알림은 건드리지 않는다', (tester) async {
    final notifications = _FakeNotifications();
    await _pump(tester, notifications);
    await _tapToggle(tester); // 이번 학기(2026년 2학기) 과목으로 예약
    final before = List.of(notifications.calls);

    await tester.tap(find.text('2026년 2학기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2026년 1학기').last);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.byKey(_bell), findsNothing);
    // 지난 학기를 보는 동안 예약을 지우거나 다시 하지 않았다.
    expect(notifications.calls, before);
  });
}
