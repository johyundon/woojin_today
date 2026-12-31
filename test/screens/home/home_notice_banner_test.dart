// 홈 위쪽 공지 칸: 어떤 공지를 모으는지, 어떻게 넘어가고 어디로 가는지 본다.

import 'dart:typed_data';

import 'package:daejin_app/screens/home/services/home_notices.dart';
import 'package:daejin_app/screens/home/widgets/home_notice_banner.dart';
import 'package:daejin_app/screens/notice/models/notice_item.dart';
import 'package:daejin_app/screens/notice/notice_detail_screen.dart';
import 'package:daejin_app/services/notice_service.dart';
import 'package:daejin_app/widgets/word_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

void main() {
  group('loadHomeNotices', () {
    test('여러 게시판의 최근 공지 3개를 새것부터 모은다', () async {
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
      final items = await loadHomeNotices(notices);
      expect(items.map((n) => n.title), ['B', 'D', 'A']);
      // 로그인이 필요한 게시판은 묻지 않는다.
      expect(notices.asked, isNot(contains(NoticeBoard.timetable)));
      expect(notices.asked, isNot(contains(NoticeBoard.mileage)));
    });

    test('한 게시판을 못 읽어도 다른 게시판 공지는 보여준다', () async {
      final items = await loadHomeNotices(
        _FakeNotices(
          {
            NoticeBoard.general: [_notice('D', '2026.11.04')],
          },
          failing: {NoticeBoard.academic},
        ),
      );
      expect(items.single.title, 'D');
    });
  });

  group('HomeNoticeBanner', () {
    Future<void> pump(WidgetTester tester, List<NoticeItem> items) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                HomeNoticeBanner(
                  load: () async => items,
                  today: DateTime(2026, 11, 7),
                  padding: const EdgeInsets.all(18),
                ),
                const Text('아래 내용'),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('보여줄 것이 없으면 칸과 여백을 숨긴다', (tester) async {
      await pump(tester, const []);
      expect(find.byType(PageView), findsNothing);
      expect(tester.getTopLeft(find.text('아래 내용')).dy, lessThan(10));
    });

    testWidgets('4초마다 다음 공지로 넘기고, 누르면 그 공지를 연다', (tester) async {
      await pump(tester, [
        _notice('수강 정정 안내', '2026.11.06', isNew: true),
        _notice('장학금 신청 안내', '2026.11.05'),
      ]);
      expect(find.text('수강 정정 안내'), findsOneWidget);
      expect(find.text('학사 공지, 11월 6일'), findsOneWidget);

      await tester.pump(HomeNoticeBanner.autoSlide);
      await tester.pumpAndSettle();
      expect(find.text('수강 정정 안내'), findsNothing);

      await tester.tap(find.text('장학금 신청 안내'));
      await tester.pumpAndSettle();
      expect(find.byType(NoticeDetailScreen), findsOneWidget);
    });

    testWidgets('긴 제목은 두 줄로 끝까지 보이고, 짧으면 칸이 낮다', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester, [_notice('개강 안내', '2026.11.06')]);
      final low = tester.getSize(find.byType(PageView)).height;
      await tester.pumpWidget(const SizedBox());

      const long = '2학기 졸업예정자 성적 포기 신청 안내';
      await pump(tester, [_notice(long, '2026.11.06')]);
      expect(tester.getSize(find.byType(PageView)).height, greaterThan(low));
      final title = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byWidgetPredicate((w) => w is WordText && w.text == long),
          matching: find.byType(RichText),
        ),
      );
      expect(title.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('날짜가 바뀌면 한 번 다시 불러온다', (tester) async {
      var loads = 0;
      Future<void> show(int day) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: HomeNoticeBanner(
                today: DateTime(2026, 11, day),
                load: () async => [_notice('공지 ${++loads}', '2026.11.06')],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(7);
      await show(7);
      expect(loads, 1);
      await show(8);
      expect(loads, 2);
      expect(find.text('공지 2'), findsOneWidget);
    });
  });
}
