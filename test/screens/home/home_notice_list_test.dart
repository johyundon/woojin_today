// 오늘 화면 "곧 챙길 것"의 학사일정·공지: 무엇을 모으는지, 어떻게 보이는지,
// 누르면 어디로 가는지 확인한다.

import 'dart:typed_data';

import 'package:daejin_app/screens/home/services/home_banner_items.dart';
import 'package:daejin_app/screens/home/widgets/home_notice_list.dart';
import 'package:daejin_app/screens/notice/models/notice_item.dart';
import 'package:daejin_app/screens/notice/notice_detail_screen.dart';
import 'package:daejin_app/services/academic_schedule_service.dart';
import 'package:daejin_app/services/notice_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

NoticeItem _notice(String title, String date, {bool isNew = false}) =>
    NoticeItem(
      title: title,
      author: '학사팀',
      date: date,
      viewCount: 1,
      tag: NoticeTag.academic,
      isNew: isNew,
      detailPath: '/n/$title',
    );

class _FakeNotices implements NoticeServiceBase {
  _FakeNotices(this.byBoard, {this.failing = const {}});

  final Map<NoticeBoard, List<NoticeItem>> byBoard;
  final Set<NoticeBoard> failing;
  final asked = <NoticeBoard>[];

  @override
  Future<List<NoticeItem>> fetchNotices(
    NoticeBoard board, {
    bool forceRefresh = false,
  }) async {
    asked.add(board);
    if (failing.contains(board)) throw Exception('실패');
    return byBoard[board] ?? const [];
  }

  @override
  Future<NoticeDetail> fetchDetail(String detailPath) =>
      throw UnimplementedError();

  @override
  Future<Uint8List> downloadAttachment(String url) =>
      throw UnimplementedError();
}

class _FakeSchedule implements AcademicScheduleServiceBase {
  _FakeSchedule(this.byMonth);

  final Map<(int, int), List<AcademicScheduleItem>> byMonth;
  final asked = <(int, int)>[];

  @override
  Future<List<AcademicScheduleItem>> fetchMonth(
    int year,
    int month, {
    bool forceRefresh = false,
  }) async {
    asked.add((year, month));
    return byMonth[(year, month)] ?? const [];
  }
}

AcademicScheduleItem _event(String title, DateTime start, [DateTime? end]) =>
    AcademicScheduleItem(start: start, end: end ?? start, title: title);

void main() {
  group('loadHomeBannerItems', () {
    test('최근 공지 3개와 2주 안 학사일정 2개를 가까운 순서로 모은다', () async {
      final notices = _FakeNotices({
        NoticeBoard.academic: [
          _notice('A', '2026.11.01'),
          _notice('B', '2026.11.06'),
          _notice('C', '2026.10.20'),
        ],
        NoticeBoard.general: [_notice('D', '2026.11.04')],
        // 일반에 같은 글이 있는 마일리지 게시판은 묻지 않는다.
        NoticeBoard.mileage: [_notice('M', '2026.11.10')],
      });
      final longEvent = _event(
        '달넘는일정',
        DateTime(2026, 11, 30),
        DateTime(2026, 12, 3),
      );
      final schedule = _FakeSchedule({
        (2026, 11): [
          _event('지난일정', DateTime(2026, 11, 1)),
          _event('진행중', DateTime(2026, 11, 18), DateTime(2026, 11, 25)),
          longEvent,
          _event('다음주', DateTime(2026, 11, 27)),
        ],
        (2026, 12): [longEvent, _event('너무먼일정', DateTime(2026, 12, 20))],
      });

      final items = await loadHomeBannerItems(
        notices: notices,
        schedule: schedule,
        now: DateTime(2026, 11, 20, 10),
      );

      expect(items.where((i) => i.notice != null).map((i) => i.notice!.title), [
        'B',
        'D',
        'A',
      ]);
      expect(items.where((i) => i.event != null).map((i) => i.event!.title), [
        '진행중',
        '다음주',
      ]);
      // 로그인이 필요한 게시판은 묻지 않는다.
      expect(notices.asked, isNot(contains(NoticeBoard.timetable)));
      expect(notices.asked, isNot(contains(NoticeBoard.mileage)));
      // 2주 뒤가 다음 달이면 다음 달도 본다.
      expect(schedule.asked, containsAll([(2026, 11), (2026, 12)]));
    });

    test('달을 넘는 학사일정은 두 달 응답에 있어도 한 번만 담는다', () async {
      final long = _event(
        '겨울방학',
        DateTime(2026, 11, 30),
        DateTime(2026, 12, 20),
      );
      final items = await loadHomeBannerItems(
        notices: _FakeNotices({}),
        schedule: _FakeSchedule({
          (2026, 11): [long],
          (2026, 12): [long],
        }),
        now: DateTime(2026, 11, 25),
      );
      expect(items.map((i) => i.event?.title), ['겨울방학']);
    });

    test('이미 시작한 방학은 빼고, 진행 중인 일정은 끝나는 날이 가까운 순서로 담는다', () async {
      final items = await loadHomeBannerItems(
        notices: _FakeNotices({}),
        schedule: _FakeSchedule({
          (2026, 12): [
            _event('겨울방학', DateTime(2026, 12, 21), DateTime(2027, 2, 28)),
            _event('겨울 계절학기', DateTime(2026, 12, 21), DateTime(2027, 1, 12)),
            _event('수업평가', DateTime(2026, 12, 1), DateTime(2027, 1, 9)),
            _event('성적 이의신청', DateTime(2026, 12, 29), DateTime(2026, 12, 31)),
          ],
        }),
        now: DateTime(2026, 12, 30),
      );
      expect(items.map((i) => i.event?.title), ['성적 이의신청', '수업평가']);
    });

    test('공지를 못 읽어도 학사일정은 보여준다', () async {
      final items = await loadHomeBannerItems(
        notices: _FakeNotices(
          {},
          failing: {NoticeBoard.academic, NoticeBoard.mileage},
        ),
        schedule: _FakeSchedule({
          (2026, 11): [_event('수강정정', DateTime(2026, 11, 9))],
        }),
        now: DateTime(2026, 11, 7),
      );
      expect(items.single.event!.title, '수강정정');
    });
  });

  group('HomeNoticeList', () {
    Future<void> pump(
      WidgetTester tester,
      List<HomeBannerItem> items, {
      VoidCallback? onOpenCalendar,
      String? hiddenEvent,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                HomeNoticeList(
                  load: () async => items,
                  onOpenCalendar: onOpenCalendar,
                  now: () => DateTime(2026, 11, 7),
                  hiddenEvent: hiddenEvent,
                ),
                const Text('아래 내용'),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('보여줄 것이 없으면 칸 자체를 숨긴다', (tester) async {
      await pump(tester, const []);
      expect(
        tester.getTopLeft(find.text('아래 내용')).dy,
        lessThan(10),
        reason: '여백도 남지 않는다',
      );
    });

    testWidgets('학사일정과 공지를 한 줄씩 모두 보여준다', (tester) async {
      await pump(tester, [
        HomeBannerItem.notice(_notice('수강 정정 안내', '2026.11.06', isNew: true)),
        HomeBannerItem.event(_event('기말고사', DateTime(2026, 11, 10))),
      ]);

      expect(find.text('수강 정정 안내'), findsOneWidget);
      expect(find.text('학사 공지, 11월 6일'), findsOneWidget);
      expect(find.text('기말고사'), findsOneWidget);
      expect(find.text('D-3'), findsOneWidget);
      expect(find.text('11월 10일 화요일'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('바로 위에서 보여 준 일정은 또 보여주지 않는다', (tester) async {
      await pump(tester, [
        HomeBannerItem.event(_event('기말고사', DateTime(2026, 11, 10))),
        HomeBannerItem.event(_event('성적 확인', DateTime(2026, 11, 12))),
      ], hiddenEvent: '기말고사');
      expect(find.text('기말고사'), findsNothing);
      expect(find.text('성적 확인'), findsOneWidget);
    });

    testWidgets('켜 둔 채 날짜가 바뀌면 끝난 일정을 빼려고 한 번 다시 불러온다', (tester) async {
      var now = DateTime(2026, 11, 7, 23, 59);
      var loads = 0;
      Future<void> show() async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: HomeNoticeList(
                now: () => now,
                load: () async {
                  loads++;
                  return [
                    HomeBannerItem.event(
                      _event(
                        now.day == 7 ? '수강정정' : '중간고사',
                        DateTime(2026, 11, now.day),
                      ),
                    ),
                  ];
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show();
      await show();
      expect(loads, 1);
      now = DateTime(2026, 11, 8);
      await show();
      await show();
      expect(loads, 2);
      expect(find.text('수강정정'), findsNothing);
      expect(find.text('중간고사'), findsOneWidget);
    });

    testWidgets('공지를 누르면 상세, 학사일정을 누르면 캘린더로 간다', (tester) async {
      var calendarOpened = 0;
      await pump(tester, [
        HomeBannerItem.event(_event('기말고사', DateTime(2026, 11, 10))),
        HomeBannerItem.notice(_notice('수강 정정 안내', '2026.11.06')),
      ], onOpenCalendar: () => calendarOpened++);

      await tester.tap(find.text('기말고사'));
      await tester.pumpAndSettle();
      expect(calendarOpened, 1);

      await tester.tap(find.text('수강 정정 안내'));
      await tester.pumpAndSettle();
      expect(find.byType(NoticeDetailScreen), findsOneWidget);
    });
  });
}
