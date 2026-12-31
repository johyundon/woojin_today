// 오늘 화면 "곧 챙길 것"의 학사일정·공지: 무엇을 모으는지, 어떻게 보이는지,
// 누르면 어디로 가는지 확인한다.

import 'dart:typed_data';

import 'package:daejin_app/screens/home/services/home_banner_items.dart';
import 'package:daejin_app/screens/home/widgets/home_notice_list.dart';
import 'package:daejin_app/screens/notice/models/notice_item.dart';
import 'package:daejin_app/screens/notice/notice_detail_screen.dart';
import 'package:daejin_app/services/academic_schedule_service.dart';
import 'package:daejin_app/services/notice_service.dart';
import 'package:daejin_app/widgets/word_text.dart';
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
    test('최근 공지 5개까지와 2주 안 학사일정 2개를 가까운 순서로 모은다', () async {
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
        'C',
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

    test('이틀 안에 챙길 일정은 2개를 넘어도 모두 담는다', () async {
      final last = DateTime(2026, 12, 31);
      final items = await loadHomeBannerItems(
        notices: _FakeNotices({}),
        schedule: _FakeSchedule({
          (2026, 12): [
            _event('성적 이의신청', DateTime(2026, 12, 29), last),
            _event('조기졸업 신청', DateTime(2026, 12, 28), last),
            _event('졸업예정자 복수전공 인정신청', DateTime(2026, 12, 28), last),
            _event('수업평가', DateTime(2026, 12, 1), DateTime(2027, 1, 9)),
          ],
        }),
        now: DateTime(2026, 12, 31, 14),
      );
      expect(items.map((i) => i.event?.title), [
        '성적 이의신청',
        '조기졸업 신청',
        '졸업예정자 복수전공 인정신청',
      ]);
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
      List<NoticeItem> notices, {
      bool loaded = true,
      Set<String> read = const {},
      VoidCallback? onMore,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeNoticeList(
              notices: notices,
              loaded: loaded,
              now: DateTime(2026, 11, 7, 9),
              read: read,
              onMore: onMore ?? () {},
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('불러오는 중에는 숨기고, 못 받았으면 알리고 공지사항으로 이어 준다', (tester) async {
      var opened = 0;
      await pump(tester, const [], loaded: false);
      expect(find.text('학교 공지'), findsNothing);
      await pump(tester, const [], onMore: () => opened++);
      await tester.tap(find.textContaining('불러오지 못했어요'));
      expect(opened, 1);
      await tester.pumpAndSettle();
    });

    testWidgets('공지 제목과 게시판·날짜, 새 글 표시를 보여주고 누르면 상세로 간다', (tester) async {
      await pump(tester, [
        _notice('수강 정정 안내', '2026.11.06', isNew: true),
        _notice('도서관 안내', '2026.11.05'),
      ]);
      expect(find.text('수강 정정 안내 새 글'), findsOneWidget);
      expect(find.text('도서관 안내'), findsOneWidget);
      expect(find.text('학사, 11월 6일'), findsOneWidget);
      await tester.tap(find.text('도서관 안내'));
      await tester.pumpAndSettle();
      expect(find.byType(NoticeDetailScreen), findsOneWidget);
      expect(find.widgetWithText(WordText, '도서관 안내'), findsOneWidget);
    });

    testWidgets('새 글 표시는 오늘·어제 올라온 안 읽은 공지에만 붙인다', (tester) async {
      final read = _notice('읽은 글', '2026.11.07', isNew: true);
      await pump(
        tester,
        [
          _notice('어제 글', '2026.11.06', isNew: true),
          _notice('지난 글', '2026.11.05', isNew: true),
          read,
        ],
        read: {read.key},
      );
      expect(find.text('어제 글 새 글'), findsOneWidget);
      expect(find.text('지난 글'), findsOneWidget);
      expect(find.text('읽은 글'), findsOneWidget);
    });
  });
}
