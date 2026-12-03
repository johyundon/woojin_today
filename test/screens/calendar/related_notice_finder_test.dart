// 학사일정 "관련 공지 보기": 제목을 낱말로 나누고, 찾은 공지 중 일정 날짜와
// 가까운 글만 남겨 순서대로 보여 주는지, 그리고 창이 목록·빈 안내·오류를
// 보여 주는지 확인한다. 공지 제목은 2026-12-03 실제 학사공지 검색 결과에서 땄다.

import 'package:daejin_app/screens/calendar/models/calendar_event.dart';
import 'package:daejin_app/screens/calendar/services/related_notice_finder.dart';
import 'package:daejin_app/screens/calendar/widgets/event_detail_sheet.dart';
import 'package:daejin_app/screens/calendar/widgets/related_notice_sheet.dart';
import 'package:daejin_app/screens/notice/models/notice_item.dart';
import 'package:daejin_app/services/notice_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

CalendarEvent _event(
  String title,
  DateTime start,
  DateTime end, {
  String id = 'school-x',
}) => CalendarEvent(
  id: id,
  startDate: start,
  endDate: end,
  label: '학사일정',
  title: title,
  color: Colors.blue,
);

NoticeItem _notice(String title, String date, [int no = 1]) => NoticeItem(
  title: title,
  author: '교무팀',
  date: date,
  viewCount: 0,
  tag: NoticeTag.academic,
  detailPath: '/bbs/daejin/188/$no/artclView.do',
);

final _winter = _event(
  '겨울 계절학기',
  DateTime(2026, 12, 21),
  DateTime(2027, 1, 12),
);

/// 낱말별로 실제처럼 결과를 돌려주는 가짜 검색.
Future<List<NoticeItem>> _search(String word) async => switch (word) {
  '겨울' => [
    _notice('2026학년도 겨울계절학기 폐강 과목 안내', '2026.11.30', 3),
    _notice('2023학년도 겨울방학 단축근무 안내', '2023.12.21', 9),
  ],
  '계절학기' => [
    _notice('2026학년도 겨울계절학기 폐강 과목 안내', '2026.11.30', 3),
    _notice('2026학년도 겨울계절학기 시행 안내', '2026.11.05', 2),
    _notice('2026학년도 겨울계절학기 타대학으로의 학점교류 안내', '2026.10.16', 1),
    _notice('2026학년도 여름계절학기 시행 안내', '2026.05.07', 8),
  ],
  _ => const [],
};

class _UnusedNotices implements NoticeServiceBase {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Future<void> _openSheet(WidgetTester tester, NoticeTitleSearch search) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showRelatedNoticeSheet(
              context,
              event: _winter,
              search: search,
              detailService: _UnusedNotices(),
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('relatedNoticeWords', () {
    test('괄호·학년도·흔한 낱말은 빼고 나눈다', () {
      expect(relatedNoticeWords('겨울 계절학기'), ['겨울', '계절학기']);
      expect(relatedNoticeWords('성적 확인 및 이의신청'), ['성적', '이의신청']);
      expect(relatedNoticeWords('보강일(4일)'), ['보강일']);
      expect(relatedNoticeWords('2026학년도 2학기 재학생 수강신청'), ['재학생', '수강신청']);
    });
  });

  group('findRelatedNotices', () {
    test('일정 90일 전~끝나는 날 사이 글만, 겹치는 글은 한 번, 낱말 많이 든 순·최신순', () async {
      final found = await findRelatedNotices(event: _winter, search: _search);
      expect(found.map((n) => n.title), [
        '2026학년도 겨울계절학기 폐강 과목 안내',
        '2026학년도 겨울계절학기 시행 안내',
        '2026학년도 겨울계절학기 타대학으로의 학점교류 안내',
      ]);
    });

    test('낱말이 덜 든 글은 뺀다(기말 수업평가 → 기말시험 공지 제외)', () async {
      final found = await findRelatedNotices(
        event: _event('기말 수업평가', DateTime(2026, 12, 1), DateTime(2026, 12, 31)),
        search: (w) async => [
          _notice('2026학년도 2학기 기말 수업평가 시행 안내', '2026.11.27', 1),
          _notice('2026학년도 2학기 기말시험 시행 안내', '2026.11.30', 2),
        ],
      );
      expect(found.map((n) => n.title), ['2026학년도 2학기 기말 수업평가 시행 안내']);
    });

    test('일부 검색만 실패하면 나머지 결과를 쓴다', () async {
      final found = await findRelatedNotices(
        event: _winter,
        search: (w) => w == '겨울' ? throw Exception('offline') : _search(w),
      );
      expect(found, hasLength(3));
    });

    test('검색이 모두 실패하면 오류를 낸다', () async {
      await expectLater(
        findRelatedNotices(
          event: _winter,
          search: (_) async => throw const NoticeException('offline'),
        ),
        throwsA(isA<NoticeException>()),
      );
    });
  });

  group('관련 공지 창', () {
    testWidgets('찾은 공지를 카드로 보여 준다', (tester) async {
      await _openSheet(tester, _search);
      expect(find.text('관련 공지'), findsOneWidget);
      expect(find.text('2026학년도 겨울계절학기 시행 안내'), findsOneWidget);
      expect(find.text('2026학년도 여름계절학기 시행 안내'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('찾은 글이 없으면 안내 문구를 보여 준다', (tester) async {
      await _openSheet(tester, (_) async => const []);
      expect(find.text('아직 이 일정과 관련된 공지가 없어요'), findsOneWidget);
    });

    testWidgets('불러오지 못하면 다시 시도할 수 있다', (tester) async {
      var fail = true;
      await _openSheet(tester, (w) async {
        if (fail) throw const NoticeException('offline');
        return _search(w);
      });
      expect(find.text('공지를 불러오지 못했어요'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();
      expect(find.text('2026학년도 겨울계절학기 시행 안내'), findsOneWidget);
    });
  });

  group('일정 상세의 버튼', () {
    Future<EventDetailAction?> openDetail(
      WidgetTester tester,
      CalendarEvent event,
    ) async {
      EventDetailAction? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async => result = await showEventDetailSheet(
                  context,
                  event: event,
                  onReminderTap: () async {},
                ),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      if (find.text('관련 공지 보기').evaluate().isNotEmpty) {
        await tester.tap(find.text('관련 공지 보기'));
        await tester.pumpAndSettle();
      }
      return result;
    }

    testWidgets('학사일정은 "관련 공지 보기"를 누르면 그 동작을 돌려준다', (tester) async {
      expect(
        await openDetail(tester, _winter),
        EventDetailAction.relatedNotices,
      );
    });

    testWidgets('직접 만든 일정에는 버튼이 없다', (tester) async {
      await openDetail(
        tester,
        _event(
          '스터디',
          DateTime(2026, 12, 3),
          DateTime(2026, 12, 3),
          id: 'local-1',
        ),
      );
      expect(find.text('관련 공지 보기'), findsNothing);
      expect(find.text('수정하기'), findsOneWidget);
    });
  });
}
