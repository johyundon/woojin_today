// 홈에 알릴 일정: 내 일정과 학사일정을 급한 순서로 모으고, 가장 급한 것을 한 줄로
// 적는다.

import 'package:daejin_app/screens/calendar/models/calendar_event.dart';
import 'package:daejin_app/screens/calendar/services/calendar_event_storage.dart';
import 'package:daejin_app/screens/home/widgets/upcoming_events.dart';
import 'package:daejin_app/services/academic_schedule_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final _now = DateTime(2026, 11, 8, 9); // 일요일

CalendarEvent _mine(
  String title,
  DateTime start, {
  DateTime? end,
  TimeOfDay? time,
  String id = 'local-1',
}) => CalendarEvent(
  id: id,
  startDate: start,
  endDate: end ?? start,
  label: '내 일정',
  title: title,
  color: Colors.blue,
  startTime: time,
);

AcademicScheduleItem _academic(String title, DateTime start, [DateTime? end]) =>
    AcademicScheduleItem(start: start, end: end ?? start, title: title);

Widget _titles(BuildContext context, List<UpcomingEvent> events) =>
    Column(children: [for (final e in events) Text(e.title)]);

void main() {
  group('pickUpcomingEvents', () {
    List<String> titles(
      List<CalendarEvent> mine,
      List<AcademicScheduleItem> academic, [
      DateTime? now,
    ]) => [
      for (final e in pickUpcomingEvents(
        mine: mine,
        academic: academic,
        now: now ?? _now,
      ))
        e.title,
    ];

    test('내 일정과 학사일정을 섞어 가까운 2개를 고르고, 지난 일정은 뺀다', () {
      expect(
        titles(
          [
            _mine('지난 약속', DateTime(2026, 11, 1)),
            _mine('스터디', DateTime(2026, 11, 12), id: 'local-a'),
            _mine('팀플', DateTime(2026, 11, 20), id: 'local-b'),
          ],
          [
            _academic('지난 학사일정', DateTime(2026, 11, 2)),
            _academic('수강정정', DateTime(2026, 11, 11)),
          ],
        ),
        ['수강정정', '스터디'],
      );
    });

    test('이틀 안에 챙길 일정은 2개를 넘어도 모두 보여 준다', () {
      final last = DateTime(2026, 12, 31);
      expect(
        titles(const [], [
          _academic('겨울방학', DateTime(2026, 12, 21), DateTime(2027, 2, 28)),
          _academic('성적 이의신청', DateTime(2026, 12, 29), last),
          _academic('조기졸업 신청', DateTime(2026, 12, 28), last),
          _academic('복수전공 인정신청', DateTime(2026, 12, 28), last),
          _academic('수업평가', DateTime(2026, 12, 1), DateTime(2027, 1, 9)),
        ], DateTime(2026, 12, 31, 14)),
        ['성적 이의신청', '조기졸업 신청', '복수전공 인정신청'],
      );
    });

    test('이미 시작한 방학은 빼고, 진행 중인 일정은 끝나는 날이 가까운 순서', () {
      expect(
        titles(const [], [
          _academic('겨울방학', DateTime(2026, 11, 2), DateTime(2027, 2, 28)),
          _academic('수업평가', DateTime(2026, 11, 3), DateTime(2026, 11, 20)),
          _academic('이의신청', DateTime(2026, 11, 5), DateTime(2026, 11, 12)),
        ]),
        ['이의신청', '수업평가'],
      );
    });

    test('달을 넘는 학사일정은 두 달에서 와도 한 번만 담는다', () {
      final long = _academic(
        '계절학기 신청',
        DateTime(2026, 11, 30),
        DateTime(2026, 12, 3),
      );
      expect(titles(const [], [long, long]), ['계절학기 신청']);
    });

    test('학교 학사일정(id가 local-로 시작하지 않음)은 내 일정으로 치지 않는다', () {
      expect(
        titles([
          _mine('학교 일정', DateTime(2026, 11, 9), id: 'academic-x'),
        ], const []),
        isEmpty,
      );
    });

    test('같은 날이면 시작 시각이 빠른 것이, 긴 일정보다 오늘 약속이 먼저다', () {
      expect(
        titles([
          _mine('긴 일정', DateTime(2026, 11, 1), end: _now, id: 'local-a'),
          _mine(
            '저녁',
            _now,
            time: const TimeOfDay(hour: 18, minute: 0),
            id: 'local-b',
          ),
          _mine(
            '점심',
            _now,
            time: const TimeOfDay(hour: 12, minute: 0),
            id: 'local-c',
          ),
        ], const []),
        ['점심', '저녁', '긴 일정'],
      );
    });
  });

  test('시작하고 한 시간이 지난 약속은 끝난 것으로 보고 다음 약속을 고른다', () {
    final mine = [
      _mine(
        '아침 스터디',
        DateTime(2026, 11, 8),
        time: const TimeOfDay(hour: 9, minute: 0),
        id: 'local-a',
      ),
      _mine(
        '저녁 약속',
        DateTime(2026, 11, 8),
        time: const TimeOfDay(hour: 18, minute: 0),
        id: 'local-b',
      ),
    ];
    UpcomingEvent? at(int hour, int minute) => pickUpcomingEvents(
      mine: mine,
      academic: const [],
      now: DateTime(2026, 11, 8, hour, minute),
    ).firstOrNull;
    expect(at(9, 59)?.title, '아침 스터디');
    expect(at(10, 0)?.title, '저녁 약속');
    expect(at(19, 0), isNull);
  });

  test('가장 급한 일정을 한 줄로 적고, 같은 날 챙길 것이 더 있으면 센다', () {
    UpcomingEvent event(
      String title,
      DateTime start, {
      DateTime? end,
      TimeOfDay? time,
    }) => UpcomingEvent(
      title: title,
      start: start,
      end: end ?? start,
      startTime: time,
    );
    final today = DateTime(2026, 11, 8);
    final before = DateTime(2026, 11, 1);
    List<(String, String, int)> groups(List<UpcomingEvent> events, int slots) =>
        [
          for (final g in groupUpcoming(events, _now, slots: slots))
            (g.label, g.title, g.more),
        ];
    expect(groups(const [], 2), isEmpty);
    final due = [
      event('이의신청', before, end: today),
      event('졸업 신청', DateTime(2026, 11, 2), end: today),
      event('휴학 신청', before, end: today),
      event('신정', DateTime(2026, 11, 9)),
      event('성적 정정', DateTime(2026, 11, 9)),
    ];
    // 칸이 둘이면 때마다 한 칸, 하나면 급한 일정을 모두 센다.
    expect(groups(due, 2), [('오늘까지', '이의신청', 2), ('내일', '성적 정정', 1)]);
    expect(groups(due, 1), [('오늘까지', '이의신청', 4)]);
    // 내일 하루인 일정과 내일부터 이어지는 일정은 한 칸에 묶는다.
    expect(
      groups([
        event('복학 신청', DateTime(2026, 11, 9), end: DateTime(2026, 11, 30)),
        event('신정', DateTime(2026, 11, 9)),
      ], 1),
      [('내일부터', '복학 신청', 1)],
    );
    // 때가 하나뿐이면 다음 일정을 옆 칸에 보여 준다.
    expect(groups(due.sublist(0, 3), 2), [
      ('오늘까지', '이의신청', 0),
      ('오늘까지', '졸업 신청', 1),
    ]);
    for (final (e, text) in [
      (event('a', today), '오늘'),
      (
        event('a', today, time: const TimeOfDay(hour: 14, minute: 0)),
        '오늘 14:00',
      ),
      (event('a', DateTime(2026, 11, 9)), '내일'),
      (event('a', DateTime(2026, 11, 10)), '모레'),
      (event('a', DateTime(2026, 11, 9), end: DateTime(2026, 11, 30)), '내일부터'),
      (event('a', DateTime(2026, 11, 15)), '7일 뒤'),
      (event('a', before, end: DateTime(2026, 11, 9)), '내일까지'),
      (event('a', before, end: DateTime(2026, 11, 12)), '11월 12일까지'),
    ]) {
      expect(whenLabel(e, _now), text);
    }
  });

  test('진행 중인 일정은 끝나는 날에 맞춰 알리고, 이틀 안이면 급하다고 본다', () {
    final start = DateTime(2026, 11, 1);
    (String, bool) at(DateTime end) =>
        (ddayLabel(start, end, _now), isDueSoon(start, end, _now));
    expect(at(DateTime(2026, 11, 8)), ('오늘까지', true));
    expect(at(DateTime(2026, 11, 9)), ('내일까지', true));
    expect(at(DateTime(2026, 11, 20)), ('진행 중', false));
    expect(
      isDueSoon(DateTime(2026, 11, 10), DateTime(2026, 11, 30), _now),
      true,
    );
    expect(
      periodText(DateTime(2026, 11, 28), DateTime(2026, 12, 2), _now),
      '11월 28일부터 12월 2일까지',
    );
  });

  testWidgets('홈이 넘겨주는 날짜가 바뀌면 받아 둔 일정 중에서 다시 고른다', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final storage = CalendarEventStorage(userId: 'card-test');
    await storage.saveAll([
      _mine('오늘 일정', DateTime(2026, 11, 8)),
      _mine('다음 일정', DateTime(2026, 11, 10), id: 'local-2'),
    ]);
    final schedule = _EmptySchedule();

    Widget card(DateTime now) => MaterialApp(
      home: Scaffold(
        body: UpcomingEvents(
          now: now,
          builder: _titles,
          storage: storage,
          schedule: schedule,
        ),
      ),
    );

    await tester.pumpWidget(card(DateTime(2026, 11, 8, 23, 59)));
    await tester.pumpAndSettle();
    expect(find.text('오늘 일정'), findsOneWidget);

    // 자정이 지나 홈이 새 날짜를 넘기면 어제 일정 대신 다음 일정을 보여준다.
    await tester.pumpWidget(card(DateTime(2026, 11, 9, 0, 0)));
    await tester.pumpAndSettle();
    expect(find.text('오늘 일정'), findsNothing);
    expect(find.text('다음 일정'), findsOneWidget);
  });

  group('학사일정 불러오기', () {
    Future<Future<void> Function(DateTime)> open(
      WidgetTester tester,
      List<CalendarEvent> mine,
      AcademicScheduleServiceBase schedule,
    ) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final storage = CalendarEventStorage(userId: 'card-academic');
      await storage.saveAll(mine);
      return (now) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: UpcomingEvents(
                now: now,
                builder: _titles,
                storage: storage,
                schedule: schedule,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      };
    }

    testWidgets('내 일정이 모두 지났으면 학사일정을 보여 준다', (tester) async {
      final show = await open(tester, [
        _mine('지난 약속', DateTime(2026, 11, 1)),
      ], _FlakySchedule());
      await show(_now);
      expect(find.text('수강정정'), findsOneWidget);
    });

    testWidgets('학사일정은 이번 달과 다음 달을 한 번씩만 묻고, 시각이 흘러도 다시 묻지 않는다', (
      tester,
    ) async {
      final schedule = _FlakySchedule();
      final show = await open(tester, const [], schedule);
      await show(DateTime(2026, 11, 8, 9, 59));
      await show(DateTime(2026, 11, 8, 10));
      await show(DateTime(2026, 11, 9));
      expect(schedule.calls, 2);
      await show(DateTime(2026, 12, 1));
      expect(schedule.calls, 4); // 달이 바뀌면 그달을 새로 읽는다.
    });

    testWidgets('못 받았으면 10분 뒤에 다시 받는다', (tester) async {
      final schedule = _FlakySchedule(failing: true);
      final show = await open(tester, const [], schedule);
      await show(DateTime(2026, 11, 8, 9));
      expect(find.text('수강정정'), findsNothing);
      schedule.failing = false;
      await show(DateTime(2026, 11, 8, 9, 9));
      expect(schedule.calls, 2);
      await show(DateTime(2026, 11, 8, 9, 10));
      expect(find.text('수강정정'), findsOneWidget);
      await show(DateTime(2026, 11, 8, 9, 30));
      expect(schedule.calls, 4);
    });
  });
}

/// [failing]이면 실패하고, 아니면 11월 11일 수강정정을 준다.
class _FlakySchedule implements AcademicScheduleServiceBase {
  _FlakySchedule({this.failing = false});
  bool failing;
  int calls = 0;

  @override
  Future<List<AcademicScheduleItem>> fetchMonth(
    int year,
    int month, {
    bool forceRefresh = false,
  }) async {
    calls++;
    if (failing) throw const AcademicScheduleException('x');
    return [_academic('수강정정', DateTime(2026, 11, 11))];
  }
}

/// 학사일정이 하나도 없다.
class _EmptySchedule implements AcademicScheduleServiceBase {
  @override
  Future<List<AcademicScheduleItem>> fetchMonth(
    int year,
    int month, {
    bool forceRefresh = false,
  }) async {
    return const [];
  }
}
