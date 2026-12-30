// 홈 "다가오는 일정" 카드(셔틀버스 카드 자리): 내 일정 → 학사일정 순으로 가장
// 가까운 일정을 고르고, 남은 날을 "D-3"처럼 보여준다.

import 'package:daejin_app/screens/calendar/models/calendar_event.dart';
import 'package:daejin_app/screens/calendar/services/calendar_event_storage.dart';
import 'package:daejin_app/screens/home/widgets/upcoming_event_card.dart';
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

void main() {
  group('pickUpcomingEvent', () {
    test('내 일정이 있으면 학사일정보다 내 일정 중 가장 가까운 것을 고른다', () {
      final e = pickUpcomingEvent(
        mine: [
          _mine('스터디', DateTime(2026, 11, 12), id: 'local-a'),
          _mine('팀플 회의', DateTime(2026, 11, 10), id: 'local-b'),
        ],
        academic: [_academic('중간고사', DateTime(2026, 11, 9))],
        now: _now,
      );
      expect(e?.title, '팀플 회의');
    });

    test('지난 일정은 빼고, 내 일정이 없으면 학사일정에서 고른다', () {
      final e = pickUpcomingEvent(
        mine: [_mine('지난 약속', DateTime(2026, 11, 1))],
        academic: [
          _academic('지난 학사일정', DateTime(2026, 11, 2)),
          _academic('수강정정', DateTime(2026, 11, 11)),
        ],
        now: _now,
      );
      expect(e?.title, '수강정정');
    });

    test('학교 학사일정(id가 local-로 시작하지 않음)은 내 일정으로 치지 않는다', () {
      final e = pickUpcomingEvent(
        mine: [_mine('학교 일정', DateTime(2026, 11, 9), id: 'academic-x')],
        academic: const [],
        now: _now,
      );
      expect(e, isNull);
    });

    test('같은 날이면 시작 시각이 빠른 것을 고른다', () {
      final e = pickUpcomingEvent(
        mine: [
          _mine(
            '저녁',
            DateTime(2026, 11, 9),
            time: const TimeOfDay(hour: 18, minute: 0),
            id: 'local-a',
          ),
          _mine(
            '아침',
            DateTime(2026, 11, 9),
            time: const TimeOfDay(hour: 8, minute: 0),
            id: 'local-b',
          ),
        ],
        academic: const [],
        now: _now,
      );
      expect(e?.title, '아침');
    });

    test('먼저 시작한 긴 일정보다 오늘 약속을 먼저 고르고, 겹친 일정을 센다', () {
      final e = pickUpcomingEvent(
        mine: [
          _mine(
            '긴 일정',
            DateTime(2026, 11, 1),
            end: DateTime(2026, 11, 30),
            id: 'local-a',
          ),
          _mine('오늘 끝남', DateTime(2026, 11, 5), end: _now, id: 'local-b'),
          _mine(
            '오늘 약속',
            DateTime(2026, 11, 8),
            time: const TimeOfDay(hour: 14, minute: 0),
            id: 'local-c',
          ),
          _mine('다음 주', DateTime(2026, 11, 16), id: 'local-d'),
        ],
        academic: const [],
        now: _now,
      );
      expect(e?.title, '오늘 약속');
      expect(e?.more, 2); // 다음 주 일정은 겹치지 않아 세지 않는다.
    });

    test('진행 중인 일정끼리는 먼저 끝나는 것을 고르고, 두 달에서 온 같은 일정은 한 번만 센다', () {
      final vacation = _academic(
        '겨울방학',
        DateTime(2026, 11, 2),
        DateTime(2027, 2, 28),
      );
      final e = pickUpcomingEvent(
        mine: const [],
        academic: [
          vacation,
          _academic('수업평가', DateTime(2026, 11, 3), DateTime(2026, 11, 12)),
          vacation,
        ],
        now: _now,
      );
      expect(e?.title, '수업평가');
      expect(e?.more, 1);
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
    UpcomingEvent? at(int hour, int minute) => pickUpcomingEvent(
      mine: mine,
      academic: const [],
      now: DateTime(2026, 11, 8, hour, minute),
    );
    expect(at(9, 59)?.title, '아침 스터디');
    expect(at(10, 0)?.title, '저녁 약속');
    expect(at(10, 0)?.more, 0);
    expect(at(19, 0), isNull);
  });

  group('D-day와 날짜 줄', () {
    UpcomingEvent event(DateTime start, {DateTime? end, TimeOfDay? time}) =>
        UpcomingEvent(
          title: 'x',
          start: start,
          end: end ?? start,
          startTime: time,
        );

    test('앞으로의 일정은 남은 날과 날짜·요일', () {
      final e = event(DateTime(2026, 11, 11));
      expect(upcomingEventDday(e, _now), 'D-3');
      expect(upcomingEventDate(e, _now), '11월 11일 수요일');
    });

    test('오늘 일정은 시각을 함께', () {
      final e = event(
        DateTime(2026, 11, 8),
        time: const TimeOfDay(hour: 14, minute: 0),
      );
      expect(upcomingEventDday(e, _now), '오늘');
      expect(upcomingEventDate(e, _now), '14:00');
    });

    test('이미 시작한 여러 날 일정은 끝나는 날', () {
      final e = event(DateTime(2026, 11, 5), end: DateTime(2026, 11, 12));
      expect(upcomingEventDday(e, _now), '진행 중');
      expect(upcomingEventDate(e, _now), '11월 12일까지');
    });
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

  for (final scale in [1.0, 1.3]) {
    testWidgets('겹친 일정은 개수를 알려 주고, 이름이 길어도 넘치지 않는다(글자 $scale배)', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final storage = CalendarEventStorage(userId: 'card-more');
      const long = '이름이 아주 길어서 여러 줄로 접히는 오늘 하는 팀 프로젝트 발표 준비 모임';
      await storage.saveAll([
        _mine(long, DateTime(2026, 11, 8)),
        _mine(
          '긴 일정',
          DateTime(2026, 11, 1),
          end: DateTime(2026, 11, 30),
          id: 'local-2',
        ),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 330,
                child: UpcomingEventCard(
                  now: _now,
                  onTap: () {},
                  storage: storage,
                  schedule: _CountingSchedule(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(long), findsOneWidget);
      expect(find.text('오늘'), findsOneWidget);
      expect(find.textContaining('일정 1개 더 있어요'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('홈이 넘겨주는 날짜가 바뀌면 받아 둔 일정 중에서 다시 고른다', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final storage = CalendarEventStorage(userId: 'card-test');
    await storage.saveAll([
      _mine('오늘 일정', DateTime(2026, 11, 8)),
      _mine('다음 일정', DateTime(2026, 11, 10), id: 'local-2'),
    ]);
    final schedule = _CountingSchedule();

    Widget card(DateTime now) => MaterialApp(
      home: Scaffold(
        body: UpcomingEventCard(
          now: now,
          onTap: () {},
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
              body: UpcomingEventCard(
                now: now,
                onTap: () {},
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

    testWidgets('켜 둔 채 마지막 내 일정이 끝나도 학사일정을 한 번 불러온다', (tester) async {
      final schedule = _FlakySchedule();
      final show = await open(tester, [
        _mine(
          '아침 약속',
          DateTime(2026, 11, 8),
          time: const TimeOfDay(hour: 9, minute: 0),
        ),
      ], schedule);
      await show(DateTime(2026, 11, 8, 9, 59));
      expect(find.text('아침 약속'), findsOneWidget);
      expect(schedule.calls, 0);

      await show(DateTime(2026, 11, 8, 10));
      expect(find.text('수강정정'), findsOneWidget);
      await show(DateTime(2026, 11, 8, 10, 1));
      expect(schedule.calls, 2); // 이번 달과 다음 달 한 번씩.
    });

    testWidgets('못 받았으면 10분 뒤에 다시 받는다', (tester) async {
      final schedule = _FlakySchedule(failing: true);
      final show = await open(tester, const [], schedule);
      await show(DateTime(2026, 11, 8, 9));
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

/// 내 일정이 있으면 학사일정은 부르지 않는다. 불렸는지만 센다.
class _CountingSchedule implements AcademicScheduleServiceBase {
  int calls = 0;

  @override
  Future<List<AcademicScheduleItem>> fetchMonth(
    int year,
    int month, {
    bool forceRefresh = false,
  }) async {
    calls++;
    return const [];
  }
}
