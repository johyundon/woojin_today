// 일정 화면의 최근 공지: 어느 게시판을 모으고, 어떻게 보이는지 확인한다.

import 'dart:typed_data';

import 'package:daejin_app/screens/calendar/widgets/notice_row.dart';
import 'package:daejin_app/screens/notice/models/notice_item.dart';
import 'package:daejin_app/screens/notice/services/recent_notices.dart';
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

void main() {
  test('로그인 없이 보는 게시판의 공지를 최근 것부터 모은다', () async {
    final notices = _FakeNotices({
      NoticeBoard.academic: [
        _notice('A', '2026.11.01'),
        _notice('B', '2026.11.06'),
      ],
      NoticeBoard.general: [_notice('D', '2026.11.04')],
      // 일반에 같은 글이 있는 마일리지 게시판은 묻지 않는다.
      NoticeBoard.mileage: [_notice('M', '2026.11.10')],
    });
    final items = await loadRecentNotices(notices);
    expect(items.map((n) => n.title), ['B', 'D', 'A']);
    expect(notices.asked, isNot(contains(NoticeBoard.timetable)));
    expect(notices.asked, isNot(contains(NoticeBoard.mileage)));
  });

  test('못 받은 게시판은 건너뛰고, 하나도 못 받았을 때만 오류를 던진다', () async {
    final some = _FakeNotices(
      {
        NoticeBoard.general: [_notice('D', '2026.11.04')],
      },
      failing: {NoticeBoard.academic},
    );
    expect(await loadRecentNotices(some, orThrow: true), hasLength(1));

    final none = _FakeNotices({}, failing: NoticeBoard.values.toSet());
    expect(await loadRecentNotices(none), isEmpty);
    await expectLater(loadRecentNotices(none, orThrow: true), throwsException);
  });

  testWidgets('제목과 게시판·날짜를 보여 주고 누르면 알린다', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NoticeRow(
            notice: _notice('도서관 안내', '2026.11.05'),
            onTap: () => taps++,
          ),
        ),
      ),
    );
    expect(find.text('학사 공지, 11월 5일'), findsOneWidget);
    await tester.tap(find.text('도서관 안내'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });
}
