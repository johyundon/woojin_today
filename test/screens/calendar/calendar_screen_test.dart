// CalendarScreen이 v7 레이아웃(헤더 월 이동 / 월간 격자 / 선택일 일정 목록)을
// 오버플로우 없이 보여주고, 날짜 선택·월 이동·알림 종 버튼이 동작하는지 확인한다.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:daejin_app/screens/calendar/calendar_screen.dart';
import 'package:daejin_app/screens/calendar/event_edit_screen.dart';
import 'package:daejin_app/screens/calendar/models/calendar_event.dart';
import 'package:daejin_app/screens/calendar/services/calendar_event_storage.dart';
import 'package:daejin_app/screens/calendar/widgets/calendar_circle_grid.dart';
import 'package:daejin_app/screens/calendar/widgets/calendar_expanded_grid.dart';
import 'package:daejin_app/screens/calendar/widgets/event_row.dart';
import 'package:daejin_app/screens/calendar/widgets/ringing_bell.dart';
import 'package:daejin_app/screens/notice/models/notice_item.dart';
import 'package:daejin_app/services/academic_schedule_service.dart';
import 'package:daejin_app/services/notice_service.dart';
import 'package:daejin_app/widgets/app_card.dart';

/// 테스트에는 알림 플러그인이 없어서, 권한 요청이 "Android/iOS가 아닌 플랫폼"
/// 분기(항상 허용)로 가도록 아무 구현도 없는 가짜 플랫폼을 꽂아 둔다.
class _FakeNotificationsPlatform extends FlutterLocalNotificationsPlatform {
  @override
  Future<void> cancel({required int id}) async {}
}

/// 달력 아래 목록의 [target]이 보이게 내린 뒤 누른다.
Future<void> _tapInList(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
}

/// 종 버튼으로 알림 설정 창을 열고, 기본값(당일) 그대로 저장한다.
Future<void> _saveDefaultReminder(WidgetTester tester) async {
  await _tapInList(tester, find.byIcon(Icons.notifications_none));
  await tester.pumpAndSettle();
  expect(find.text('언제 알려 드릴까요?'), findsOneWidget);
  await tester.tap(find.text('저장'));
  await tester.pumpAndSettle();
}

/// 예약·취소된 알림을 기록하는 가짜 iOS 플랫폼(권한은 항상 허용). "며칠 전"을
/// 여러 개 넣으면 날짜마다 예약되고, 끄거나 지우면 전부 취소되는지 확인할 때 쓴다.
class _RecordingIosPlatform extends IOSFlutterLocalNotificationsPlugin {
  final scheduled = <int, DateTime>{};
  final cancelled = <int>{};
  bool granted = true;

  @override
  Future<bool?> requestPermissions({
    bool sound = false,
    bool alert = false,
    bool badge = false,
    bool provisional = false,
    bool critical = false,
    bool carPlay = false,
    bool providesAppNotificationSettings = false,
  }) async => granted;

  @override
  Future<void> zonedSchedule({
    required int id,
    String? title,
    String? body,
    required tz.TZDateTime scheduledDate,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
    DarwinNotificationDetails? notificationDetails,
  }) async {
    cancelled.remove(id);
    scheduled[id] = DateTime(
      scheduledDate.year,
      scheduledDate.month,
      scheduledDate.day,
      scheduledDate.hour,
      scheduledDate.minute,
    );
  }

  @override
  Future<void> cancel({required int id}) async => cancelled.add(id);

  /// 지금 걸려 있는(예약 후 취소되지 않은) 알림 시각들, 빠른 순.
  List<DateTime> get active => [
    for (final e in scheduled.entries)
      if (!cancelled.contains(e.key)) e.value,
  ]..sort();
}

/// 알림 예약(zonedSchedule)은 Android에서 플러그인이 반드시 있어야 해서(없으면
/// null 오류) 플러그인이 없는 테스트 환경에서는 iOS로 두고 돌린다 — iOS 쪽은
/// 플러그인이 없으면 아무 일도 하지 않고 지나간다. 테스트 도구 규칙상 설정은
/// 테스트 본문이 끝나기 전에 되돌려야 한다.
Future<void> _withIosPlatform(Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

/// 학교 서버 대신 [items] 중 요청한 달에 걸친 일정만 돌려주는 가짜 학사일정 서비스.
class _FakeSchedule implements AcademicScheduleServiceBase {
  _FakeSchedule([this.items = const [], this.fail = false]);

  final List<AcademicScheduleItem> items;
  final bool fail;
  final requested = <String>[];

  @override
  Future<List<AcademicScheduleItem>> fetchMonth(
    int year,
    int month, {
    bool forceRefresh = false,
  }) async {
    requested.add('$year-$month');
    if (fail) throw const AcademicScheduleException('fail');
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 0);
    return items
        .where((i) => !i.end.isBefore(start) && !i.start.isAfter(end))
        .toList();
  }
}

/// 예전 샘플 일정과 같은 날짜·제목의 이번 달 학사일정(기존 테스트가 기대는 값).
List<AcademicScheduleItem> _thisMonthSchedule() {
  final now = DateTime.now();
  AcademicScheduleItem item(int startDay, int endDay, String title) =>
      AcademicScheduleItem(
        start: DateTime(now.year, now.month, startDay),
        end: DateTime(now.year, now.month, endDay),
        title: title,
      );
  return [
    item(1, 4, '2026학년도 2학기 수강신청 변경'),
    item(6, 7, '2026학년도 2학기 수강정정 기간'),
    item(8, 11, '2027학년도 대학입학전형 수시모집 원서접수'),
    item(14, 15, '왕방축제'),
    item(17, 19, '수료생 재심사 등록'),
    item(20, 23, '수료생 재심사 등록'),
    item(21, 21, '수업평가 참여 기간'),
    item(28, 28, '2학기 수업일수 1/4선'),
  ];
}

/// 맨 위 제목: 올해면 "11월", 아니면 "2027년 1월".
String _monthTitle(DateTime d) =>
    d.year == DateTime.now().year ? '${d.month}월' : '${d.year}년 ${d.month}월';

/// 아래 일정 영역의 카드 제목. 상세 팝업에도 같은 제목이 있어서
/// 카드([EventRow]) 안의 글자만 찾는다.
Finder _card(String title) =>
    find.descendant(of: find.byType(EventRow), matching: find.text(title));

/// 지금 보이는 달의 [day]일 칸. 달력 앞줄에는 지난달 끝 날짜(23일 이후)가,
/// 뒷줄에는 다음 달 첫 날짜(14일 이전)가 함께 보여서 `.first`만 쓰면 지난달
/// 칸을 누를 수 있다(12-10에 12-30 대신 11-30을 눌러 실패했다).
///
/// 아래 일정 줄에도 날짜가 적혀 있어 달력 안에서만 찾는다.
Finder _dayInMonth(int day) {
  final cells = find.descendant(
    of: find.byType(CalendarCircleGrid),
    matching: find.text('$day'),
  );
  return day > 15 ? cells.last : cells.first;
}

Future<void> _pump(WidgetTester tester, {_FakeSchedule? schedule}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CalendarScreen(scheduleService: schedule ?? _FakeSchedule()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    // 앱은 시작할 때 NotificationService.initialize()에서 서울 시간대를 정한다.
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
  });

  setUp(() {
    FlutterLocalNotificationsPlatform.instance = _FakeNotificationsPlatform();
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('넓은 화면(펼친 듀오)에서는 그날 일정 목록이 달력 오른쪽에 나란히 보인다', (tester) async {
    tester.view.physicalSize = const Size(951, 669);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: CalendarScreen(scheduleService: _FakeSchedule())),
    );
    await tester.pumpAndSettle();

    // 목록 제목이 달력 아래가 아니라 오른쪽 위에 있다.
    final dayTitle = tester.getTopLeft(find.text('다가오는 일정'));
    expect(dayTitle.dx, greaterThan(951 * 0.55));
    expect(dayTitle.dy, lessThan(669 / 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('현재 연/월 헤더, 요일 줄, 선택일 안내가 보인다', (tester) async {
    await _pump(tester);
    final now = DateTime.now();

    expect(tester.takeException(), isNull);
    expect(find.text(_monthTitle(now)), findsOneWidget);
    for (final label in ['월', '화', '수', '목', '금', '토', '일']) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('다가오는 일정'), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
  });

  testWidgets('학사일정이 있는 날을 누르면 그날 일정 카드가 보인다', (tester) async {
    await _pump(tester, schedule: _FakeSchedule(_thisMonthSchedule()));

    // 이번 달 14~15일 "왕방축제".
    await tester.tap(find.text('14').first);
    await tester.pumpAndSettle();

    expect(_card('왕방축제'), findsOneWidget);
    expect(find.text('일정 1개'), findsOneWidget);
    // 시간이 없는 학사일정은 "종일" 글자 없이 보인다.
    expect(find.text('종일'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('일정이 없는 날은 안내 문구가 나온다', (tester) async {
    await _pump(tester, schedule: _FakeSchedule(_thisMonthSchedule()));

    // 학사일정이 없는 날(예: 12일).
    await tester.tap(find.text('12').first);
    await tester.pumpAndSettle();

    expect(find.text('이 날은 일정이 없어요'), findsOneWidget);
    // 바로 적을 수 있게 추가 버튼을 함께 둔다.
    await _tapInList(tester, find.text('일정 추가하기'));
    await tester.pumpAndSettle();
    expect(find.byType(EventEditScreen), findsOneWidget);
  });

  testWidgets('월 이동 버튼으로 이전/다음 달로 넘어가고 그 달 일정이 보인다', (tester) async {
    await _pump(tester);
    final now = DateTime.now();
    final next = DateTime(now.year, now.month + 1);

    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(find.text(_monthTitle(next)), findsOneWidget);
    expect(find.text('${next.month}월 일정'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    expect(find.text(_monthTitle(now)), findsOneWidget);
  });

  testWidgets('달력을 왼쪽으로 밀면 다음 달, 오른쪽으로 밀면 이전 달로 넘어간다', (tester) async {
    await _pump(tester);
    final now = DateTime.now();
    final next = DateTime(now.year, now.month + 1);
    final grid = find.byType(CalendarCircleGrid);

    await tester.fling(grid, const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text(_monthTitle(next)), findsOneWidget);

    await tester.fling(grid, const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text(_monthTitle(now)), findsOneWidget);

    // 살짝 천천히 끌기만 하면 달이 바뀌지 않는다.
    await tester.drag(grid, const Offset(-40, 0));
    await tester.pumpAndSettle();
    expect(find.text(_monthTitle(now)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('공지를 누르면 그때 최근 공지를 받아 보여 주고, 못 받으면 다시 시도하게 한다', (tester) async {
    final notices = _FakeNotices();
    await tester.pumpWidget(
      MaterialApp(
        home: CalendarScreen(
          scheduleService: _FakeSchedule(_thisMonthSchedule()),
          noticeService: notices,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(notices.calls, 0);

    await tester.tap(find.text('공지'));
    await tester.pumpAndSettle();
    expect(find.text('공지를 불러오지 못했어요'), findsOneWidget);

    notices.fail = false;
    await _tapInList(tester, find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('수강 정정 안내'), findsWidgets);
    expect(find.text('공지 모두 보기'), findsOneWidget);
    expect(find.text('다가오는 일정'), findsNothing);

    // 일정으로 돌아갔다 와도 다시 받지 않는다.
    final calls = notices.calls;
    await _tapInList(tester, find.text('일정').first);
    await tester.pumpAndSettle();
    expect(find.text('다가오는 일정'), findsOneWidget);
    await _tapInList(tester, find.text('공지'));
    await tester.pumpAndSettle();
    expect(notices.calls, calls);
  });

  testWidgets('날짜를 누르면 그날 일정이, 다시 누르면 다가오는 일정이 보인다', (tester) async {
    await _pump(tester, schedule: _FakeSchedule(_thisMonthSchedule()));
    expect(find.text('다가오는 일정'), findsOneWidget);

    await tester.tap(find.text('21').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('월 21일 '), findsWidgets);
    expect(find.text('일정 2개'), findsOneWidget);
    expect(_card('수업평가 참여 기간'), findsOneWidget);
    expect(find.text('다가오는 일정'), findsNothing);

    await tester.tap(find.text('21').first);
    await tester.pumpAndSettle();
    expect(find.text('다가오는 일정'), findsOneWidget);
  });

  testWidgets('다가오는 일정은 가까운 순서이고, 지난 일정은 빠지며, 이틀 안의 일정만 강조한다', (tester) async {
    final now = DateTime.now();
    AcademicScheduleItem item(int from, int to, String title) =>
        AcademicScheduleItem(
          start: DateTime(now.year, now.month, now.day + from),
          end: DateTime(now.year, now.month, now.day + to),
          title: title,
        );
    await CalendarEventStorage().saveAll([
      for (final i in [
        item(-9, 60, '긴 방학'),
        item(5, 5, '닷새 뒤'),
        item(2, 3, '모레'),
        item(-3, -1, '지난 일정'),
      ])
        CalendarEvent(
          id: 'local-${i.title}',
          startDate: i.start,
          endDate: i.end,
          label: '내 일정',
          title: i.title,
          color: Colors.blue,
        ),
    ]);
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: CalendarScreen(scheduleService: _FakeSchedule())),
    );
    await tester.pumpAndSettle();

    final rows = tester.widgetList<EventRow>(find.byType(EventRow)).toList();
    expect([for (final r in rows) r.event.title], ['모레', '닷새 뒤', '긴 방학']);
    final tags = tester.widgetList<DdayTag>(find.byType(DdayTag));
    // 가장 가까운 일정은 남보라 큰 칸이고, 나머지는 빨갛게 강조하지 않는다.
    expect([for (final r in rows) r.featured], [true, false, false]);
    expect([for (final t in tags) t.due], [false, false]);
    expect(find.text('D-2'), findsOneWidget);
    expect(find.text('진행 중'), findsOneWidget);
  });

  testWidgets('달력을 아래로 끌면 펼쳐져 일정 막대가 보이고, 날짜를 누르면 접힌다', (tester) async {
    await _pump(tester, schedule: _FakeSchedule(_thisMonthSchedule()));
    // 처음엔 접힌(점) 달력이다. 12일엔 일정이 없어 목록 카드도 없다.
    await tester.tap(find.text('12').first);
    await tester.pumpAndSettle();
    expect(find.byType(CalendarExpandedGrid), findsNothing);
    expect(_card('왕방축제'), findsNothing);

    await tester.drag(find.text('15').first, const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarExpandedGrid), findsOneWidget);
    // 14~15일이 주를 넘으면 막대가 두 줄로 나뉘므로 하나 이상.
    expect(_card('왕방축제'), findsWidgets);
    expect(tester.takeException(), isNull);

    // 펼친 달력에서 날짜를 누르면 접히고 그날 일정 목록이 나온다.
    await tester.tap(find.text('14').first);
    await tester.pumpAndSettle();
    expect(find.byType(CalendarExpandedGrid), findsNothing);
    expect(find.text('일정 1개'), findsOneWidget);
    expect(_card('왕방축제'), findsOneWidget); // 카드
    // 시안대로 한 장 스크롤 화면으로 바꾸면서 끌어서 펼치기·손잡이·첫 안내는
    // 숨겼다(코드는 남김, 2026-11-15). 다시 켜면 이 테스트도 다시 켠다.
  }, skip: true);

  testWidgets('손잡이를 누르면 펼쳐지고, 다시 누르면 접힌다', (tester) async {
    await _pump(tester, schedule: _FakeSchedule(_thisMonthSchedule()));
    await tester.tap(find.byKey(const ValueKey('expand-handle-down')));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarExpandedGrid), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('expand-handle-up')));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarExpandedGrid), findsNothing);
    // 시안대로 한 장 스크롤 화면으로 바꾸면서 끌어서 펼치기·손잡이·첫 안내는
    // 숨겼다(코드는 남김, 2026-11-15). 다시 켜면 이 테스트도 다시 켠다.
  }, skip: true);

  testWidgets('처음 들어오면 "아래로 끌면…" 안내가 한 번 뜨고, 닫으면 다시 안 뜬다', (tester) async {
    await _pump(tester, schedule: _FakeSchedule(_thisMonthSchedule()));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('아래로 끌면 일정이 달력에 보여요'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('expand-hint')),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('아래로 끌면 일정이 달력에 보여요'), findsNothing);

    // 다시 들어와도 뜨지 않는다.
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, schedule: _FakeSchedule(_thisMonthSchedule()));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('아래로 끌면 일정이 달력에 보여요'), findsNothing);
    // 시안대로 한 장 스크롤 화면으로 바꾸면서 끌어서 펼치기·손잡이·첫 안내는
    // 숨겼다(코드는 남김, 2026-11-15). 다시 켜면 이 테스트도 다시 켠다.
  }, skip: true);

  testWidgets('펼친 달력을 위로 끌면 다시 접힌다', (tester) async {
    await _pump(tester, schedule: _FakeSchedule(_thisMonthSchedule()));
    await tester.drag(find.text('15').first, const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarExpandedGrid), findsOneWidget);

    await tester.drag(find.text('15').first, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarExpandedGrid), findsNothing);
    // 시안대로 한 장 스크롤 화면으로 바꾸면서 끌어서 펼치기·손잡이·첫 안내는
    // 숨겼다(코드는 남김, 2026-11-15). 다시 켜면 이 테스트도 다시 켠다.
  }, skip: true);

  testWidgets('학사일정 카드를 누르면 상세 팝업이 뜨고, 삭제/수정 버튼은 없다', (tester) async {
    await _pump(tester, schedule: _FakeSchedule(_thisMonthSchedule()));

    await tester.tap(find.text('14').first);
    await tester.pumpAndSettle();
    await _tapInList(tester, _card('왕방축제'));
    await tester.pumpAndSettle();

    expect(find.text('날짜'), findsOneWidget);
    // 시간이 없는 일정은 카드와 팝업 모두 "종일"·"시간" 줄 없이 보인다.
    expect(find.text('시간'), findsNothing);
    expect(find.text('종일'), findsNothing);
    expect(find.text('알림 없음'), findsOneWidget);
    expect(find.text('삭제하기'), findsNothing);
    expect(find.text('수정하기'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('일정 카드를 누르는 동안 살짝 작아졌다가 떼면 돌아온다', (tester) async {
    await _pump(tester, schedule: _FakeSchedule(_thisMonthSchedule()));
    await tester.tap(find.text('14').first);
    await tester.pumpAndSettle();

    double scale() => tester
        .widget<AnimatedScale>(
          find.ancestor(
            of: _card('왕방축제'),
            matching: find.byType(AnimatedScale),
          ),
        )
        .scale;
    expect(scale(), 1);

    final gesture = await tester.startGesture(tester.getCenter(_card('왕방축제')));
    await tester.pump(const Duration(milliseconds: 150));
    expect(scale(), lessThan(1));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(), 1);
    // 손을 떼면 상세 팝업이 열린다.
    expect(find.text('날짜'), findsOneWidget);
  });

  testWidgets('일정 추가 화면의 날짜는 시트에서 시작~끝을 한 번에 고른다', (tester) async {
    await _pump(tester);
    final now = DateTime.now();
    const sunFirst = ['일', '월', '화', '수', '목', '금', '토'];
    String pill(DateTime d) => '${d.month}.${d.day} ${sunFirst[d.weekday % 7]}';

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(pill(now)).first);
    await tester.pumpAndSettle();

    // 영어 기본 창이 아니라 한국어 제목·연월이 보인다.
    expect(find.text('날짜 고르기'), findsOneWidget);
    expect(find.text('${now.year}년 ${now.month}월'), findsOneWidget);
    expect(find.text('OK'), findsNothing);

    // 다음 달로 넘겨 3일 → 1일(시작보다 앞이라 새 시작) → 4일을 누르면 1~4일.
    await tester.tap(find.byIcon(Icons.chevron_right_rounded).last);
    await tester.pumpAndSettle();
    final first = DateTime(now.year, now.month + 1, 1);
    final fourth = DateTime(now.year, now.month + 1, 4);
    await tester.tap(find.text('3').last);
    await tester.pump();
    expect(find.textContaining('끝나는 날짜를 골라 주세요'), findsOneWidget);
    await tester.tap(find.text('1').last);
    await tester.pump();
    await tester.tap(find.text('4').last);
    await tester.pump();
    expect(
      find.text('${first.month}월 1일 ~ ${first.month}월 4일'),
      findsOneWidget,
    );

    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('날짜 고르기'), findsNothing);
    expect(find.text(pill(first)), findsOneWidget);
    expect(find.text(pill(fourth)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('날짜 시트에서 하루만 고르고 저장하면 하루짜리가 된다', (tester) async {
    await _pump(tester);
    final now = DateTime.now();
    const sunFirst = ['일', '월', '화', '수', '목', '금', '토'];
    String pill(DateTime d) => '${d.month}.${d.day} ${sunFirst[d.weekday % 7]}';

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(pill(now)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.chevron_right_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('2').last);
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    final second = DateTime(now.year, now.month + 1, 2);
    expect(find.text(pill(second)), findsNWidgets(2));
  });

  group('학사일정 연결', () {
    testWidgets('이번 달에 남은 일정이 적으면 다음 달까지 받고, 넉넉하면 더 묻지 않는다', (tester) async {
      final now = DateTime.now();
      final next = DateTime(now.year, now.month + 1);
      final few = _FakeSchedule([
        AcademicScheduleItem(
          start: DateTime(next.year, next.month, 6),
          end: DateTime(next.year, next.month, 8),
          title: '성적 정정 기간',
        ),
      ]);
      await _pump(tester, schedule: few);
      expect(few.requested, [
        '${now.year}-${now.month}',
        '${next.year}-${next.month}',
      ]);
      expect(_card('성적 정정 기간'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      final today = DateTime(now.year, now.month, now.day);
      final many = _FakeSchedule([
        for (var i = 0; i < 3; i++)
          AcademicScheduleItem(start: today, end: today, title: '일정 $i'),
      ]);
      await _pump(tester, schedule: many);
      expect(many.requested, ['${now.year}-${now.month}']);
    });

    testWidgets('보여 줄 일정도 없이 못 받으면 목록 자리에서 다시 시도하게 한다', (tester) async {
      final schedule = _FakeSchedule(const [], true);
      await _pump(tester, schedule: schedule);
      expect(find.text('학사일정을 불러오지 못했어요'), findsOneWidget);
      expect(find.text('다가오는 일정이 없어요'), findsNothing);
      expect(schedule.requested.length, 1);

      await _tapInList(tester, find.text('다시 시도'));
      await tester.pumpAndSettle();
      expect(schedule.requested.length, 2);
    });

    testWidgets('이미 시작한 방학은 챙길 것으로 세지 않는다', (tester) async {
      final now = DateTime.now();
      DateTime day(int d) => DateTime(now.year, now.month, now.day + d);
      await _pump(
        tester,
        schedule: _FakeSchedule([
          AcademicScheduleItem(start: day(-3), end: day(1), title: '겨울방학'),
          AcademicScheduleItem(start: day(0), end: day(0), title: '성적 확인'),
        ]),
      );
      expect(find.textContaining('남은 일정 1개'), findsOneWidget);
      final tags = tester.widgetList<DdayTag>(find.byType(DdayTag));
      expect([for (final t in tags) (t.label, t.due)], [('내일까지', false)]);
      // 오늘 일정은 큰 칸에 나온다.
      expect(
        tester.widget<EventRow>(find.byType(EventRow).first).event.title,
        '성적 확인',
      );
    });
  });

  testWidgets('다른 달이나 고른 날에서 오늘 버튼으로 돌아온다', (tester) async {
    await _pump(tester);
    final back = find.byKey(const ValueKey('calendar-today'));
    expect(back, findsNothing);

    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    await tester.tap(_dayInMonth(9));
    await tester.pumpAndSettle();
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.text(_monthTitle(DateTime.now())), findsOneWidget);
    expect(find.text('다가오는 일정'), findsOneWidget);
    expect(back, findsNothing);
  });

  group('학사일정 저장', () {
    testWidgets('저장된 샘플 일정은 빠지고 받아온 학사일정이 저장된다', (tester) async {
      final now = DateTime.now();
      await CalendarEventStorage().saveAll([
        CalendarEvent(
          id: 'sample-1',
          startDate: DateTime(now.year, now.month, 12),
          endDate: DateTime(now.year, now.month, 12),
          label: '학사일정',
          title: '가짜 샘플 일정',
          color: Colors.blue,
        ),
      ]);
      final schedule = _FakeSchedule(_thisMonthSchedule());
      await _pump(tester, schedule: schedule);

      expect(schedule.requested.first, '${now.year}-${now.month}');
      await tester.tap(find.text('12').first);
      await tester.pumpAndSettle();
      expect(_card('가짜 샘플 일정'), findsNothing);

      final saved = await CalendarEventStorage().loadAll();
      expect(saved.any((e) => e.id.startsWith('sample-')), isFalse);
      expect(saved.any((e) => e.title == '왕방축제'), isTrue);
    });

    testWidgets('달을 넘기면 그 달 학사일정을 받는다', (tester) async {
      final schedule = _FakeSchedule();
      await _pump(tester, schedule: schedule);
      final now = DateTime.now();
      final next = DateTime(now.year, now.month + 1);

      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pumpAndSettle();
      expect(schedule.requested.last, '${next.year}-${next.month}');
    });

    testWidgets('받기에 실패하면 저장된 일정을 그대로 두고 안내한다', (tester) async {
      final now = DateTime.now();
      await CalendarEventStorage().saveAll([
        CalendarEvent(
          id: 'school-${now.year}${now.month.toString().padLeft(2, '0')}12-저장된 학사일정',
          startDate: DateTime(now.year, now.month, 12),
          endDate: DateTime(now.year, now.month, 12),
          label: '학사일정',
          title: '저장된 학사일정',
          color: Colors.blue,
        ),
      ]);
      await _pump(tester, schedule: _FakeSchedule(const [], true));

      expect(find.textContaining('학사일정을 불러오지 못했어요'), findsOneWidget);
      await tester.tap(find.text('12').first);
      await tester.pumpAndSettle();
      expect(_card('저장된 학사일정'), findsOneWidget);
    });
  });

  group('학사일정 알림', () {
    /// 학사일정(종일) 하나를 저장해 두고 [selectDay]를 선택한 채로 연다.
    Future<void> pumpWithAcademicEvent(
      WidgetTester tester, {
      required DateTime start,
      required DateTime end,
    }) async {
      final today = DateTime.now();
      final item = AcademicScheduleItem(
        start: start,
        end: end,
        title: '수강신청 변경 기간',
      );
      await CalendarEventStorage().saveAll([
        CalendarEvent(
          id: item.id,
          startDate: start,
          endDate: end,
          label: '학사일정',
          title: '수강신청 변경 기간',
          color: Colors.purple,
        ),
      ]);
      await _pump(tester, schedule: _FakeSchedule([item]));
      // 오늘이 일정 기간 안이면 이미 선택돼 있다. 아니면 시작일을 눌러 연다.
      final todayDate = DateTime(today.year, today.month, today.day);
      if (todayDate.isBefore(start) || todayDate.isAfter(end)) {
        if (start.month == today.month) {
          await tester.tap(_dayInMonth(start.day));
        } else if (start.isAfter(todayDate)) {
          await tester.tap(find.byIcon(Icons.chevron_right_rounded));
        }
        // 지난달에 시작한 일정은 이번 달에 머문다(테스트가 직접 옮긴다). 예전엔
        // 이때도 다음 달로 넘어가서 매달 1~2일에 테스트가 실패했다.
        await tester.pumpAndSettle();
      }
    }

    DateTime day(int offset) {
      final t = DateTime.now();
      return DateTime(t.year, t.month, t.day + offset);
    }

    String md(DateTime d) => '${d.month}월 ${d.day}일';

    testWidgets('하루짜리: 켜면 그 날 오전 9시에 알림이 울린다는 팝업이 뜨고 알림이 걸린다', (tester) async {
      await _withIosPlatform(() async {
        final date = day(1);
        await pumpWithAcademicEvent(tester, start: date, end: date);

        await _saveDefaultReminder(tester);

        expect(find.text('알림이 설정됐어요'), findsOneWidget);
        expect(find.text('${md(date)} 오전 9시에\n알림이 울려요'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);

        await tester.tap(find.text('확인'));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.notifications_active), findsOneWidget);
        final saved = await CalendarEventStorage().loadAll();
        expect(
          saved.single.reminderAt,
          DateTime(date.year, date.month, date.day, 9),
        );
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('여러 날(내일~모레): 고른 시작일만 팝업에 나오고 마감일은 따로 안 걸린다', (tester) async {
      await _withIosPlatform(() async {
        final start = day(1);
        final end = day(2);
        await pumpWithAcademicEvent(tester, start: start, end: end);

        await _saveDefaultReminder(tester);

        expect(find.text('${md(start)} 오전 9시에\n알림이 울려요'), findsOneWidget);
        await tester.tap(find.text('확인'));
        await tester.pumpAndSettle();

        // 상세 팝업에는 고른 날만 짧게 "시작일"로 보인다.
        await _tapInList(tester, _card('수강신청 변경 기간'));
        await tester.pumpAndSettle();
        expect(find.text('시작일'), findsOneWidget);
        expect(find.text('삭제하기'), findsNothing); // 학사일정은 알림만 된다
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('이미 시작된 일정(어제~내일): 고를 줄이 없어 날짜 추가를 안내하고, 그냥 저장하면 알림은 꺼진 채다', (
      tester,
    ) async {
      await _withIosPlatform(() async {
        await pumpWithAcademicEvent(tester, start: day(-1), end: day(1));

        await _tapInList(tester, find.byIcon(Icons.notifications_none));
        await tester.pumpAndSettle();
        expect(find.text('아래 날짜 추가로 알림 받을 날을 골라 주세요'), findsOneWidget);
        await tester.tap(find.text('저장'));
        await tester.pumpAndSettle();

        expect(find.text('알림이 설정됐어요'), findsNothing);
        expect(find.byIcon(Icons.notifications_none), findsOneWidget);
      });
    });

    testWidgets('기간이 전부 지난 일정(그저께~어제)은 알림이 안 걸린다', (tester) async {
      await _withIosPlatform(() async {
        await pumpWithAcademicEvent(tester, start: day(-2), end: day(-1));
        // 선택된 날(오늘)에는 이 일정이 안 걸리므로 어제를 눌러 연다.
        final yesterday = day(-1);
        if (yesterday.month == DateTime.now().month) {
          await tester.tap(_dayInMonth(yesterday.day));
        } else {
          await tester.tap(
            find.byIcon(Icons.chevron_left_rounded),
          ); // 지난달 말일이 어제
          await tester.pumpAndSettle();
          // 달력 첫 줄에 그 전달의 같은 날짜가 함께 보일 수 있어 뒤쪽을 누른다.
          await tester.tap(find.text('${yesterday.day}').last);
        }
        await tester.pumpAndSettle();

        // 지난 날은 목록에 없어서, 저장해도 알림이 걸리지 않는다.
        await _saveDefaultReminder(tester);

        expect(find.text('알림이 설정됐어요'), findsNothing);
        expect(find.byIcon(Icons.notifications_none), findsWidgets);
      });
    });
  });

  group('내 일정', () {
    /// 내 일정 하나를 미리 저장해 두고 화면을 연다. [daysAhead]가 1이면 내일
    /// 일정이라, 알림 시각이 이미 지나 못 거는 일 없이 알림 테스트를 할 수 있다.
    Future<void> pumpWithMyEvent(
      WidgetTester tester, {
      List<int> days = const [0],
      TimeOfDay? endTime,
      TimeOfDay start = const TimeOfDay(hour: 15, minute: 0),
      int daysAhead = 0,
    }) async {
      final today = DateTime.now();
      final date = DateTime(today.year, today.month, today.day + daysAhead);
      await CalendarEventStorage().saveAll([
        CalendarEvent(
          id: 'local-1',
          startDate: date,
          endDate: date,
          label: '내 일정',
          title: '팀플 회의',
          color: Colors.blue,
          startTime: start,
          endTime: endTime,
          location: '도서관 3층',
          reminderDaysBefore: days,
        ),
      ]);
      await _pump(tester);
      if (daysAhead > 0) {
        // 다음 달이면 달을 넘긴 뒤(그 달 1일이 선택됨) 그 날짜를 누른다.
        if (date.month != today.month) {
          await tester.tap(find.byIcon(Icons.chevron_right_rounded));
          await tester.pumpAndSettle();
        }
        await tester.tap(_dayInMonth(date.day));
        await tester.pumpAndSettle();
      }
    }

    testWidgets('카드에는 시간 없이 장소만 보이고, 상세 팝업에 전부 나온다', (tester) async {
      await pumpWithMyEvent(tester);

      // 카드 왼쪽 시간 칸은 숨겼다(사용자 요청, 2026-11-14).
      expect(find.text('15:00'), findsNothing);
      expect(find.text('도서관 3층'), findsOneWidget);

      await _tapInList(tester, _card('팀플 회의'));
      await tester.pumpAndSettle();

      expect(find.text('15:00'), findsOneWidget); // 팝업의 시간 줄
      expect(find.text('도서관 3층'), findsNWidgets(2));
      expect(find.text('당일'), findsOneWidget); // 알림 줄
      expect(find.text('삭제하기'), findsOneWidget);
      expect(find.text('수정하기'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('삭제하기 → 확인창에서 취소하면 그대로, 삭제하면 사라지고 저장도 지워진다', (tester) async {
      await pumpWithMyEvent(tester);

      await _tapInList(tester, _card('팀플 회의'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제하기'));
      await tester.pumpAndSettle();
      expect(find.text('일정을 삭제할까요?'), findsOneWidget);
      expect(find.textContaining("'팀플 회의' 일정이 삭제되고"), findsOneWidget);

      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(_card('팀플 회의'), findsOneWidget);

      await _tapInList(tester, _card('팀플 회의'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제'));
      await tester.pumpAndSettle();

      expect(_card('팀플 회의'), findsNothing);
      expect(find.text('다가오는 일정이 없어요'), findsOneWidget);
      final saved = await CalendarEventStorage().loadAll();
      expect(saved.any((e) => e.id == 'local-1'), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('알림 종 버튼을 누르면 종이 울리는 애니메이션이 재생된다', (tester) async {
      await _withIosPlatform(() async {
        await pumpWithMyEvent(tester, days: const [], daysAhead: 1);

        double bellAngle() => tester
            .widget<Transform>(
              find.descendant(
                of: find.byType(RingingBell),
                matching: find.byType(Transform),
              ),
            )
            .transform
            .entry(1, 0);

        expect(bellAngle(), 0);
        await _tapInList(tester, find.byIcon(Icons.notifications_none));
        await tester.pumpAndSettle(); // 알림 설정 창
        await tester.tap(find.text('저장'));
        await tester.pump(); // 알림 켜짐 반영
        await tester.pump(const Duration(milliseconds: 80));
        expect(bellAngle(), isNot(0)); // 흔들리는 중

        await tester.pumpAndSettle();
        expect(bellAngle().abs(), lessThan(0.001)); // 다 울리고 제자리
      });
    });

    testWidgets('알림 종 버튼으로 켜면 "당일" 알림이 걸리고 저장된다', (tester) async {
      await _withIosPlatform(() async {
        await pumpWithMyEvent(tester, days: const [], daysAhead: 1);

        await _saveDefaultReminder(tester);
        expect(find.byIcon(Icons.notifications_active), findsOneWidget);

        final saved = await CalendarEventStorage().loadAll();
        expect(saved.single.reminderDaysBefore, [0]);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('이미 지난 시각은 설정 창에 안 보이고, 저장해도 알림은 켜지지 않는다', (tester) async {
      // 오늘 일정의 "당일" 알림은 오늘 오전 9시라, 9시 전에 돌리면 아직 안 지났다.
      if (DateTime.now().hour < 9) return;
      await pumpWithMyEvent(
        tester,
        days: const [],
        start: const TimeOfDay(hour: 0, minute: 0),
      );

      await _tapInList(tester, find.byIcon(Icons.notifications_none));
      await tester.pumpAndSettle();
      expect(find.text('당일'), findsNothing);
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.notifications_none), findsOneWidget);
      final saved = await CalendarEventStorage().loadAll();
      expect(saved.single.hasReminder, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('알림이 켜진 일정을 지난 시각으로 고쳐 저장하면 일정은 저장되고 팝업이 뜬다', (tester) async {
      // 오늘 일정의 "당일" 알림은 오늘 오전 9시라, 9시 전에 돌리면 아직 안 지났다.
      if (DateTime.now().hour < 9) return;
      await pumpWithMyEvent(tester, start: const TimeOfDay(hour: 0, minute: 0));

      await _tapInList(tester, _card('팀플 회의'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('수정하기'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, '팀플 회의'), '새벽 회의');
      await tester.pump();
      await tester.tap(find.text('저장하기'));
      await tester.pumpAndSettle();

      expect(find.text('이미 지난 시간이에요'), findsOneWidget);
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();

      expect(_card('새벽 회의'), findsOneWidget);
      final saved = await CalendarEventStorage().loadAll();
      expect(saved.single.title, '새벽 회의'); // 일정은 저장됐고
      expect(saved.single.hasReminder, isFalse); // 알림만 빠졌다
      expect(tester.takeException(), isNull);
    });

    testWidgets('시간이 있는 일정도 기본 알림은 그날 오전 9시에 걸린다', (tester) async {
      final platform = _RecordingIosPlatform();
      FlutterLocalNotificationsPlatform.instance = platform;
      await _withIosPlatform(() async {
        await pumpWithMyEvent(
          tester,
          days: const [],
          daysAhead: 1,
          start: const TimeOfDay(hour: 23, minute: 59),
        );

        await _saveDefaultReminder(tester);

        final t = DateTime.now();
        expect(platform.active, [DateTime(t.year, t.month, t.day + 1, 9)]);
        expect(find.byIcon(Icons.notifications_active), findsOneWidget);
      });
    });

    testWidgets('켜져 있는 알림을 종 버튼으로 끄면 알림이 사라진다', (tester) async {
      await pumpWithMyEvent(tester, daysAhead: 1);

      // 체크를 모두 풀고 저장하면 꺼진다.
      await _tapInList(tester, find.byIcon(Icons.notifications_active));
      await tester.pumpAndSettle();
      await tester.tap(find.text('당일'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.notifications_none), findsOneWidget);
      final saved = await CalendarEventStorage().loadAll();
      expect(saved.single.hasReminder, isFalse);
    });

    testWidgets('수정하기 → 값이 채워져 있고 시간은 하나뿐이며, 고쳐 저장하면 반영된다', (tester) async {
      await _withIosPlatform(() async {
        // 예전에 15~16시 구간으로 저장된 일정.
        await pumpWithMyEvent(
          tester,
          endTime: const TimeOfDay(hour: 16, minute: 0),
          daysAhead: 1,
        );

        await _tapInList(tester, _card('팀플 회의'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('수정하기'));
        await tester.pumpAndSettle();

        expect(find.text('일정 수정'), findsOneWidget);
        expect(find.widgetWithText(TextField, '팀플 회의'), findsOneWidget);
        expect(find.widgetWithText(TextField, '도서관 3층'), findsOneWidget);
        expect(find.text('15:00'), findsOneWidget);
        expect(find.text('16:00'), findsNothing); // 끝나는 시간 칸이 없다

        await tester.enterText(
          find.widgetWithText(TextField, '팀플 회의'),
          '졸업 작품 회의',
        );
        await tester.pump();
        await tester.tap(find.text('저장하기'));
        await tester.pumpAndSettle();

        expect(_card('졸업 작품 회의'), findsOneWidget);
        final saved = await CalendarEventStorage().loadAll();
        expect(saved.single.title, '졸업 작품 회의');
        expect(saved.single.id, 'local-1'); // 새로 만들어진 게 아니라 고쳐진 것
        expect(saved.single.startTime, const TimeOfDay(hour: 15, minute: 0));
        expect(saved.single.endTime, isNull); // 구간이 아니라 시간 하나만 남는다
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('수정 화면에는 알림 칩이 없고, 저장해도 알림 날짜는 그대로다', (tester) async {
      await _withIosPlatform(() async {
        // 날짜가 지나 알림이 꺼지지 않게 넉넉히 뒤 일정으로 한다.
        await pumpWithMyEvent(tester, days: const [7, 1], daysAhead: 20);

        await _tapInList(tester, _card('팀플 회의'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('수정하기'));
        await tester.pumpAndSettle();
        for (final label in ['없음', '10분 전', '1시간 전']) {
          expect(find.text(label), findsNothing);
        }

        await tester.tap(find.text('저장하기'));
        await tester.pumpAndSettle();
        if (find.text('확인').evaluate().isNotEmpty) {
          await tester.tap(find.text('확인'));
          await tester.pumpAndSettle();
        }

        final saved = await CalendarEventStorage().loadAll();
        expect(saved.single.reminderDaysBefore, [7, 1]);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('알림 설정 창: 버튼으로 며칠 전을 고르면 그날 알림이 걸리고, 지난 날은 막힌다', (
      tester,
    ) async {
      final platform = _RecordingIosPlatform();
      FlutterLocalNotificationsPlatform.instance = platform;
      await _withIosPlatform(() async {
        await pumpWithMyEvent(tester, days: const [], daysAhead: 2);
        final today = DateTime.now();
        DateTime at(int daysBefore) =>
            DateTime(today.year, today.month, today.day + 2 - daysBefore, 9);

        await _tapInList(tester, find.byIcon(Icons.notifications_none));
        await tester.pumpAndSettle();
        // 처음엔 당일만 골라져 있다.
        bool selected(String label) =>
            tester
                .widget<Semantics>(
                  find
                      .ancestor(
                        of: find.text(label),
                        matching: find.byWidgetPredicate(
                          (w) => w is Semantics && w.properties.button == true,
                        ),
                      )
                      .first,
                )
                .properties
                .selected ==
            true;
        expect(selected('당일'), isTrue);
        expect(selected('1일 전'), isFalse);

        // 모레 일정이면 3일 전부터는 이미 지나 목록에 없다.
        for (final past in ['3일 전', '1주 전', '2주 전', '30일 전']) {
          expect(find.text(past), findsNothing);
        }

        // 1일 전을 켜고, 당일은 끈다.
        await tester.tap(find.text('1일 전'));
        await tester.tap(find.text('당일'));
        await tester.pumpAndSettle();
        expect(selected('1일 전'), isTrue);
        expect(selected('당일'), isFalse);

        await tester.tap(find.text('저장'));
        await tester.pump(const Duration(milliseconds: 500));

        // 1일 전(내일 오전 9시)만 걸렸다.
        final saved = await CalendarEventStorage().loadAll();
        expect(platform.active, [at(1)]);
        expect(saved.single.reminderDaysBefore, [1]);
        await tester.pumpAndSettle();
      });
    });

    testWidgets('날짜 추가로 고른 날도 걸리고, 체크를 모두 풀면 알림이 모두 취소된다', (tester) async {
      final platform = _RecordingIosPlatform();
      FlutterLocalNotificationsPlatform.instance = platform;
      await _withIosPlatform(() async {
        await pumpWithMyEvent(tester, days: const [], daysAhead: 20);
        await _tapInList(tester, find.byIcon(Icons.notifications_none));
        await tester.pumpAndSettle();
        await tester.tap(find.text('2주 전'));
        await tester.pumpAndSettle();
        // "날짜 추가"로 내일(= 19일 전)을 고른다(오늘 오전 9시는 지났을 수 있다).
        final now = DateTime.now();
        final tomorrow = DateTime(now.year, now.month, now.day + 1);
        await tester.tap(find.text('날짜 추가'));
        await tester.pumpAndSettle();
        if (tomorrow.month != now.month) {
          await tester.tap(find.byIcon(Icons.chevron_right_rounded).last);
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('${tomorrow.day}').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('저장').last);
        await tester.pumpAndSettle();
        // 직접 고른 날은 "19일 전"이 아니라 날짜로 보인다.
        final todayLabel = '${tomorrow.month}월 ${tomorrow.day}일';
        expect(find.text(todayLabel), findsOneWidget);
        await tester.tap(find.text('저장'));
        await tester.pumpAndSettle();
        expect(platform.active.length, 3); // 내일(19일 전), 2주 전, 당일

        // 상세 팝업에는 짧게 보이고, "설정"으로 같은 창이 열린다.
        await _tapInList(tester, _card('팀플 회의'));
        await tester.pumpAndSettle();
        expect(find.text('$todayLabel 외 2개'), findsOneWidget);
        await tester.tap(find.text('설정'));
        await tester.pumpAndSettle();
        for (final label in [todayLabel, '2주 전', '당일']) {
          await tester.tap(find.text(label));
        }
        await tester.pumpAndSettle();
        await tester.tap(find.text('저장'));
        await tester.pumpAndSettle();

        expect(platform.active, isEmpty);
        expect(find.text('알림 없음'), findsOneWidget);
        final saved = await CalendarEventStorage().loadAll();
        expect(saved.single.hasReminder, isFalse);
      });
    });

    testWidgets('일정을 지우면 날짜마다 걸린 알림이 모두 취소된다', (tester) async {
      final platform = _RecordingIosPlatform();
      FlutterLocalNotificationsPlatform.instance = platform;
      await _withIosPlatform(() async {
        await pumpWithMyEvent(tester, days: const [], daysAhead: 20);
        await _tapInList(tester, find.byIcon(Icons.notifications_none));
        await tester.pumpAndSettle();
        await tester.tap(find.text('2주 전'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('저장'));
        await tester.pumpAndSettle();
        expect(platform.active.length, 2);

        await _tapInList(tester, _card('팀플 회의'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('삭제하기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('삭제').last);
        await tester.pumpAndSettle();

        expect(platform.active, isEmpty);
        expect(await CalendarEventStorage().loadAll(), isEmpty);
      });
    });

    testWidgets('권한이 꺼져 알림을 못 바꾸면 화면도 걸려 있던 알림도 예전 그대로다', (tester) async {
      final platform = _RecordingIosPlatform();
      FlutterLocalNotificationsPlatform.instance = platform;
      await _withIosPlatform(() async {
        await pumpWithMyEvent(tester, days: const [], daysAhead: 2);
        await _saveDefaultReminder(tester);
        final before = platform.active;
        expect(before, hasLength(1));

        platform.granted = false;
        await _tapInList(tester, find.byIcon(Icons.notifications_active));
        await tester.pumpAndSettle();
        await tester.tap(find.text('1일 전'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('저장'));
        await tester.pumpAndSettle();

        expect(find.textContaining('알림 권한을 허용해 주세요'), findsOneWidget);
        expect(platform.active, before);
        final saved = await CalendarEventStorage().loadAll();
        expect(saved.single.reminderDaysBefore, [0]);
      });
    });

    testWidgets('다른 달에 일정을 추가하면 그 달 학사일정도 받는다', (tester) async {
      await _withIosPlatform(() async {
        final schedule = _FakeSchedule();
        await _pump(tester, schedule: schedule);
        final now = DateTime.now();
        final next = DateTime(now.year, now.month + 1, 2);
        const sunFirst = ['일', '월', '화', '수', '목', '금', '토'];

        await tester.tap(find.byIcon(Icons.add_rounded));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, '스터디');
        await tester.tap(
          find
              .text('${now.month}.${now.day} ${sunFirst[now.weekday % 7]}')
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.chevron_right_rounded).last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('2').last);
        await tester.pump();
        await tester.tap(find.text('저장'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('저장하기'));
        await tester.pumpAndSettle();

        expect(_card('스터디'), findsOneWidget);
        expect(schedule.requested.toSet(), {
          '${now.year}-${now.month}',
          '${next.year}-${next.month}',
        });
      });
    });

    testWidgets('X로 닫으면 아무것도 바뀌지 않는다', (tester) async {
      await pumpWithMyEvent(tester);

      await _tapInList(tester, _card('팀플 회의'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('수정하기'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, '팀플 회의'), '바꾼 제목');
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      expect(_card('팀플 회의'), findsOneWidget);
      expect(_card('바꾼 제목'), findsNothing);
    });
  });

  group('새 일정', () {
    testWidgets('+ 버튼: 제목이 비면 저장 비활성 → 입력하고 저장하면 목록에 추가된다', (tester) async {
      await _withIosPlatform(() async {
        await _pump(tester);

        await tester.tap(find.byIcon(Icons.add_rounded));
        await tester.pumpAndSettle();
        expect(find.text('새 일정'), findsOneWidget);
        // 시간은 하나(09:00)뿐이고, 알림 칩은 숨겨져 있다(종 버튼에서 정함).
        expect(find.text('09:00'), findsOneWidget);
        expect(find.text('10:00'), findsNothing);
        expect(find.text('10분 전'), findsNothing);

        ElevatedButton saveButton() => tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, '저장하기'),
        );
        expect(saveButton().onPressed, isNull);

        await tester.enterText(find.byType(TextField).first, '스터디');
        await tester.pump();
        expect(saveButton().onPressed, isNotNull);

        await tester.tap(find.text('저장하기'));
        await tester.pumpAndSettle();
        // 기본 당일 알림(오늘 오전 9시)이 이미 지났으면 안내 팝업이 뜬다.
        final past = find.text('이미 지난 시간이에요').evaluate().isNotEmpty;
        if (past) {
          await tester.tap(find.text('확인'));
          await tester.pumpAndSettle();
        }

        expect(_card('스터디'), findsOneWidget);
        final saved = await CalendarEventStorage().loadAll();
        final added = saved.singleWhere((e) => e.title == '스터디');
        expect(added.isUserEvent, isTrue);
        expect(added.startTime, const TimeOfDay(hour: 9, minute: 0));
        expect(added.endTime, isNull);
        expect(added.reminderDaysBefore, past ? isEmpty : [0]);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('종일 스위치를 켜면 시간 칸이 사라지고, 저장하면 종일 일정이 된다', (tester) async {
      await _withIosPlatform(() async {
        await _pump(tester);

        await tester.tap(find.byIcon(Icons.add_rounded));
        await tester.pumpAndSettle();
        expect(find.text('시간'), findsOneWidget);

        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(find.text('시간'), findsNothing);

        await tester.enterText(find.byType(TextField).first, '하루 종일 행사');
        await tester.pump();
        await tester.tap(find.text('저장하기'));
        await tester.pumpAndSettle();
        if (find.text('확인').evaluate().isNotEmpty) {
          await tester.tap(find.text('확인'));
          await tester.pumpAndSettle();
        }

        final saved = await CalendarEventStorage().loadAll();
        expect(
          saved.singleWhere((e) => e.title == '하루 종일 행사').isAllDay,
          isTrue,
        );
      });
    });

    testWidgets('작은 화면(360x640)에서도 수정 화면과 상세 팝업이 넘치지 않는다', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: CalendarScreen(
            scheduleService: _FakeSchedule(_thisMonthSchedule()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('14').first);
      await tester.pumpAndSettle();
      await _tapInList(tester, _card('왕방축제'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(10, 10)); // 팝업 닫기
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

class _FakeNotices implements NoticeServiceBase {
  bool fail = true;
  int calls = 0;

  @override
  Future<List<NoticeItem>> fetchNotices(
    NoticeBoard board, {
    bool forceRefresh = false,
  }) async {
    calls++;
    if (fail) throw Exception('x');
    return const [
      NoticeItem(
        title: '수강 정정 안내',
        author: '학사팀',
        date: '2026.11.06',
        viewCount: 1,
        tag: NoticeTag.academic,
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
