// NoticeScreen이 학사공지·마일리지장학 공지를 받아 최신순으로 보여주고, 분류 칩·
// 읽음·북마크·상세(실제 본문/첨부)·불러오기 실패·새로고침이 동작하는지 확인한다.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:daejin_app/screens/notice/models/notice_item.dart';
import 'package:daejin_app/screens/notice/notice_detail_screen.dart';
import 'package:daejin_app/screens/notice/notice_screen.dart';
import 'package:daejin_app/screens/notice/widgets/notice_list_card.dart';
import 'package:daejin_app/services/notice_service.dart';

class _FakeNotices implements NoticeServiceBase {
  bool timetableExpired = false;

  /// 일반·장학 게시판 목록. 일반에는 마일리지장학 공지가 함께 올라온다.
  bool failGeneral = false;
  List<NoticeItem> general = const [
    NoticeItem(
      title: '2026학년도 1학기 마일리지장학 대상자 공지',
      author: '학생복지팀',
      date: '2026.08.05',
      viewCount: 2233,
      tag: NoticeTag.general,
      detailPath: '/g-m1',
    ),
  ];
  List<NoticeItem> scholarship = const [];
  List<NoticeItem> career = const [];
  final boards = <NoticeBoard>[];
  final forceFlags = <bool>[];
  final detailCalls = <String>[];
  final downloadCalls = <String>[];
  Object? downloadError;

  /// 공지별 본문(검색 테스트용). 없으면 공통 본문을 돌려준다.
  final bodies = <String, String>{};

  @override
  Future<List<NoticeItem>> fetchNotices(
    NoticeBoard board, {
    bool forceRefresh = false,
  }) async {
    forceFlags.add(forceRefresh);
    boards.add(board);
    if (board == NoticeBoard.timetable) {
      if (timetableExpired) throw const NoticeLoginRequiredException();
      return const [
        NoticeItem(
          title: '2026학년도 2학기 종합강의시간표 안내',
          author: '학사팀',
          date: '2026.11.02',
          viewCount: 3021,
          tag: NoticeTag.timetable,
          detailPath: '/t1',
        ),
      ];
    }
    if (board == NoticeBoard.general) {
      if (failGeneral) throw const NoticeException('fail');
      return general;
    }
    if (board == NoticeBoard.scholarship) return scholarship;
    if (board == NoticeBoard.career) return career;
    if (board == NoticeBoard.mileage) {
      return const [
        NoticeItem(
          title: '2026학년도 1학기 마일리지장학 대상자 공지',
          author: '학생복지팀',
          date: '2026.08.05',
          viewCount: 2233,
          tag: NoticeTag.mileage,
          detailPath: '/m1',
          hasAttachment: true,
        ),
      ];
    }
    return const [
      NoticeItem(
        title: '부·복수전공 이수신청 안내',
        author: '학사팀',
        date: '2026.10.29',
        viewCount: 94,
        tag: NoticeTag.academic,
        isNew: true,
        detailPath: '/a1',
        hasAttachment: true,
      ),
      NoticeItem(
        title: '학사팀 업무 일시 중단 안내',
        author: '학사팀',
        date: '2026.10.20',
        viewCount: 85,
        tag: NoticeTag.academic,
        isNew: true,
        detailPath: '/a2',
      ),
      NoticeItem(
        title: '중간시험 수업평가 시행 안내',
        author: '교무팀',
        date: '2026.10.01',
        viewCount: 394,
        tag: NoticeTag.academic,
        detailPath: '/a3',
      ),
    ];
  }

  @override
  Future<Uint8List> downloadAttachment(String url) async {
    downloadCalls.add(url);
    if (downloadError case final e?) throw e;
    return Uint8List.fromList([1, 2, 3]);
  }

  @override
  Future<NoticeDetail> fetchDetail(String detailPath) async {
    detailCalls.add(detailPath);
    return NoticeDetail(
      title: '부·복수전공 이수신청 안내',
      author: '학사팀',
      date: '2026.10.29',
      viewCount: 95,
      body: bodies[detailPath] ?? '1. 관련 : 학칙 시행세칙\n\n가. 이수신청 대상 : 재학생',
      attachments: const [
        NoticeAttachment(name: '붙임 1 안내문.xlsx', url: 'https://x/1'),
        NoticeAttachment(name: '붙임 2 서식.hwp', url: 'https://x/2'),
      ],
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  _FakeNotices service, {
  String? loginCookie,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: NoticeScreen(service: service, loginCookie: loginCookie),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('넓은 화면(펼친 듀오)에서는 공지 카드가 두 장씩 나란히 놓인다', (tester) async {
    tester.view.physicalSize = const Size(951, 669);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: NoticeScreen(service: _FakeNotices())),
    );
    await tester.pumpAndSettle();

    final cards = find.byType(NoticeListCard);
    expect(cards, findsWidgets);
    final first = tester.getTopLeft(cards.at(0));
    final second = tester.getTopLeft(cards.at(1));
    expect(second.dy, first.dy); // 같은 줄
    expect(second.dx, greaterThan(first.dx + 300)); // 오른쪽 칸
    expect(tester.takeException(), isNull);
  });

  group('검색', () {
    testWidgets('제목에 검색어가 있는 공지만 남기고 결과 수를 보여준다', (tester) async {
      await _pump(tester, _FakeNotices());

      await tester.enterText(find.byType(TextField), '수업평가');
      await tester.pumpAndSettle();

      expect(find.text('중간시험 수업평가 시행 안내'), findsOneWidget);
      expect(find.text('부·복수전공 이수신청 안내'), findsNothing);
      expect(find.text("'수업평가' 검색 결과 1건"), findsOneWidget);
    });

    testWidgets('본문에만 있는 검색어도 찾고, 찾은 문장을 카드에 보여준다', (tester) async {
      final service = _FakeNotices()
        ..bodies['/a2'] = '10월 30일 업무 중단 동안 셔틀버스 운행 시간도 바뀝니다.';
      await _pump(tester, service);

      await tester.enterText(find.byType(TextField), '셔틀');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.text('학사팀 업무 일시 중단 안내'), findsOneWidget);
      expect(find.text('부·복수전공 이수신청 안내'), findsNothing);
      expect(
        find.textContaining('셔틀버스 운행', findRichText: true),
        findsOneWidget,
      );
      // 본문은 처음 검색할 때 한 번만 받는다.
      final calls = service.detailCalls.length;
      await tester.enterText(find.byType(TextField), '셔틀버스');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(service.detailCalls.length, calls);
    });

    testWidgets('한 글자이거나 아직 쓰는 중이면 본문을 요청하지 않는다', (tester) async {
      final service = _FakeNotices();
      await _pump(tester, service);
      final before = service.detailCalls.length;

      await tester.enterText(find.byType(TextField), '수');
      await tester.pump(const Duration(seconds: 2));
      await tester.enterText(find.byType(TextField), '수업');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(find.byType(TextField), '수업평');
      await tester.pump(const Duration(milliseconds: 400));
      expect(service.detailCalls.length, before);
      expect(find.text('중간시험 수업평가 시행 안내'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(service.detailCalls.length, greaterThan(before));
    });

    testWidgets('맞는 공지가 없으면 안내하고, 지우기 버튼으로 전체 목록이 돌아온다', (tester) async {
      await _pump(tester, _FakeNotices());

      await tester.enterText(find.byType(TextField), '없는검색어');
      await tester.pumpAndSettle();
      expect(find.text("'없는검색어'와 맞는 공지가 없어요"), findsOneWidget);
      expect(find.text('부·복수전공 이수신청 안내'), findsNothing);

      await tester.tap(find.byIcon(Icons.cancel_rounded));
      await tester.pumpAndSettle();
      expect(find.text('부·복수전공 이수신청 안내'), findsOneWidget);
      expect(find.textContaining('검색 결과'), findsNothing);
    });
  });

  testWidgets('게시판들을 최신순으로 합쳐 보여주고, 학과·행사 칩은 숨긴다', (tester) async {
    await _pump(tester, _FakeNotices());

    expect(tester.takeException(), isNull);
    expect(find.text('놓치면 안 되는 공지'), findsOneWidget);
    expect(find.text('새 글 2개'), findsOneWidget);
    final labels = ['전체', '일반', '학사', '장학', '취업'];
    for (final label in labels) {
      expect(find.text(label), findsWidgets);
    }
    // 칩은 전체 → 일반 → 학사 → 장학 → 취업 순서로 놓인다.
    final lefts = [
      for (final label in labels) tester.getTopLeft(find.text(label).first).dx,
    ];
    expect(lefts, [...lefts]..sort());
    expect(find.text('마일리지'), findsNothing);
    expect(find.text('학과'), findsNothing);
    expect(find.text('행사'), findsNothing);

    double topOf(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(topOf('부·복수전공 이수신청 안내'), lessThan(topOf('중간시험 수업평가 시행 안내')));
    expect(find.text('학사팀 · 10.29'), findsOneWidget);
  });

  testWidgets('마일리지 게시판은 따로 읽지 않고, 마일리지장학 공지는 일반에서 보인다', (tester) async {
    final service = _FakeNotices();
    await _pump(tester, service);
    expect(service.boards, isNot(contains(NoticeBoard.mileage)));

    await tester.tap(find.text('일반').first);
    await tester.pumpAndSettle();
    expect(find.text('2026학년도 1학기 마일리지장학 대상자 공지'), findsOneWidget);
    expect(find.text('부·복수전공 이수신청 안내'), findsNothing);
  });

  testWidgets('일반·장학 칩은 각 게시판 공지만 보이고, 전체에서는 겹치는 글을 한 번만 보인다', (tester) async {
    const shared = NoticeItem(
      title: '장학 계좌번호 입력 안내',
      author: '학생복지팀',
      date: '2026.10.25',
      viewCount: 10,
      tag: NoticeTag.general,
      detailPath: '/g1',
    );
    final service = _FakeNotices()
      ..general = const [shared]
      ..scholarship = const [
        NoticeItem(
          title: '장학 계좌번호 입력 안내',
          author: '학생복지팀',
          date: '2026.10.25',
          viewCount: 10,
          tag: NoticeTag.scholarship,
          detailPath: '/s1',
        ),
        NoticeItem(
          title: '국가근로장학생 모집 안내',
          author: '학생복지팀',
          date: '2026.10.24',
          viewCount: 20,
          tag: NoticeTag.scholarship,
          detailPath: '/s2',
        ),
      ];
    await _pump(tester, service);
    expect(
      service.boards,
      containsAll([NoticeBoard.general, NoticeBoard.scholarship]),
    );
    expect(find.text('장학 계좌번호 입력 안내'), findsOneWidget);

    await tester.tap(find.text('일반').first);
    await tester.pumpAndSettle();
    expect(find.text('장학 계좌번호 입력 안내'), findsOneWidget);
    expect(find.text('국가근로장학생 모집 안내'), findsNothing);
    expect(find.text('부·복수전공 이수신청 안내'), findsNothing);

    await tester.tap(find.text('장학').first);
    await tester.pumpAndSettle();
    expect(find.text('장학 계좌번호 입력 안내'), findsOneWidget);
    expect(find.text('국가근로장학생 모집 안내'), findsOneWidget);
    expect(find.text('2026학년도 1학기 마일리지장학 대상자 공지'), findsNothing);
  });

  testWidgets('취업 칩을 누르면 취업 공지만 보인다', (tester) async {
    final service = _FakeNotices()
      ..career = const [
        NoticeItem(
          title: '[추천채용] 기술엔지니어 모집',
          author: '취업지원팀',
          date: '2026.11.04',
          viewCount: 30,
          tag: NoticeTag.career,
          detailPath: '/c1',
        ),
      ];
    await _pump(tester, service);
    expect(service.boards, contains(NoticeBoard.career));

    await tester.ensureVisible(find.text('취업').first);
    await tester.tap(find.text('취업').first);
    await tester.pumpAndSettle();
    expect(find.text('[추천채용] 기술엔지니어 모집'), findsOneWidget);
    expect(find.text('부·복수전공 이수신청 안내'), findsNothing);
  });

  testWidgets('공지를 열면 실제 본문과 첨부파일이 보이고, 새 글 개수가 줄어 유지된다', (tester) async {
    final service = _FakeNotices();
    await _pump(tester, service);

    await tester.tap(find.text('부·복수전공 이수신청 안내'));
    await tester.pumpAndSettle();

    expect(service.detailCalls, ['/a1']);
    expect(find.textContaining('이수신청 대상 : 재학생'), findsOneWidget);
    expect(find.text('95'), findsOneWidget);
    expect(find.text('붙임 1 안내문.xlsx'), findsOneWidget);
    expect(find.text('붙임 2 서식.hwp'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    expect(find.text('새 글 1개'), findsOneWidget);

    // 화면을 새로 열어도(저장된 읽음 상태를 불러와서) 그대로 1개.
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, service);
    expect(find.text('새 글 1개'), findsOneWidget);
  });

  testWidgets('북마크한 공지는 맨 위로 올라가고, 해제하면 원래 자리로 돌아간다', (tester) async {
    await _pump(tester, _FakeNotices());
    const target = '중간시험 수업평가 시행 안내'; // 학사 3건 중 가장 오래된 것
    const newest = '부·복수전공 이수신청 안내';

    double topOf(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(topOf(target), greaterThan(topOf(newest)));

    await tester.tap(find.byIcon(Icons.bookmark_border_rounded).at(2));
    await tester.pumpAndSettle();
    expect(topOf(target), lessThan(topOf(newest)));

    // 화면을 나갔다 와도 북마크가 남아 있다.
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, _FakeNotices());
    expect(topOf(target), lessThan(topOf(newest)));

    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pumpAndSettle();
    expect(topOf(target), greaterThan(topOf(newest)));
  });

  testWidgets('한 게시판을 못 불러오면 안내를 띄우고, 다시 시도하면 채운다', (tester) async {
    final service = _FakeNotices()..failGeneral = true;
    await _pump(tester, service);

    expect(find.text('일반공지를 불러오지 못했어요'), findsOneWidget);
    expect(find.text('부·복수전공 이수신청 안내'), findsOneWidget);

    service.failGeneral = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('일반공지를 불러오지 못했어요'), findsNothing);
    expect(find.text('2026학년도 1학기 마일리지장학 대상자 공지'), findsOneWidget);
  });

  testWidgets('당겨서 새로고침하면 캐시를 무시하고 새로 받는다', (tester) async {
    final service = _FakeNotices();
    await _pump(tester, service);
    expect(service.forceFlags, [false, false, false, false]);

    await tester.fling(find.text('부·복수전공 이수신청 안내'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(service.forceFlags.skip(4), [true, true, true, true]);
  });

  testWidgets('"새 글 알림"은 기본 꺼짐이고, 저장된 값을 보여주며 끄면 저장된다', (tester) async {
    final prefs = SharedPreferencesAsync();
    await _pump(tester, _FakeNotices());
    expect(find.byIcon(Icons.notifications_none), findsOneWidget);

    await prefs.setBool('notice_watch_enabled', true);
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, _FakeNotices());
    expect(find.byIcon(Icons.notifications_active), findsOneWidget);

    await tester.tap(find.byIcon(Icons.notifications_active));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.notifications_none), findsOneWidget);
    // 안내는 맨 위 배너로 뜨고 잠시 뒤 사라진다.
    expect(find.text('새 공지 알림을 껐어요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('새 공지 알림을 껐어요'), findsNothing);
    expect(await prefs.getBool('notice_watch_enabled'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('공지사항 화면을 열면 홈 종 아이콘의 새 공지 표시를 지운다', (tester) async {
    final prefs = SharedPreferencesAsync();
    await prefs.setStringList('notice_watch_pending', ['2026.10.29-새 공지']);
    await _pump(tester, _FakeNotices());
    expect(await prefs.getStringList('notice_watch_pending'), isNull);
  });

  group('종합강의시간표 공지(로그인 필요)', () {
    testWidgets('로그인 정보가 없으면 요청하지 않고, 오류도 띄우지 않는다', (tester) async {
      final service = _FakeNotices();
      await _pump(tester, service);
      expect(service.boards, isNot(contains(NoticeBoard.timetable)));
      expect(find.text('2026학년도 2학기 종합강의시간표 안내'), findsNothing);
      expect(find.textContaining('종합강의시간표 공지'), findsNothing);
    });

    testWidgets('로그인했으면 다른 공지와 함께 최신순 맨 위에 보인다', (tester) async {
      final service = _FakeNotices();
      await _pump(tester, service, loginCookie: 'JSESSIONID=j1');
      expect(service.boards, contains(NoticeBoard.timetable));
      expect(find.text('2026학년도 2학기 종합강의시간표 안내'), findsOneWidget);
      final top = tester.getTopLeft(find.text('2026학년도 2학기 종합강의시간표 안내'));
      final next = tester.getTopLeft(find.text('부·복수전공 이수신청 안내'));
      expect(top.dy, lessThan(next.dy));
    });

    testWidgets('로그인하지 않았으면 "종합강의시간표" 칩이 없다', (tester) async {
      await _pump(tester, _FakeNotices());
      expect(find.text('종합강의시간표'), findsNothing);
    });

    testWidgets('"종합강의시간표" 칩을 누르면 시간표 공지만 보인다', (tester) async {
      await _pump(tester, _FakeNotices(), loginCookie: 'JSESSIONID=j1');
      // 칩 줄의 칩(목록 카드의 분류 표시와 구분하려고 첫 번째를 누른다). 칩이
      // 많아 화면 밖에 있을 수 있어 먼저 보이게 민다.
      await tester.ensureVisible(find.text('종합강의시간표').first);
      await tester.tap(find.text('종합강의시간표').first);
      await tester.pumpAndSettle();
      expect(find.text('2026학년도 2학기 종합강의시간표 안내'), findsOneWidget);
      expect(find.text('부·복수전공 이수신청 안내'), findsNothing);
      expect(find.text('2026학년도 1학기 마일리지장학 대상자 공지'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('로그인이 만료됐으면 다시 로그인하라고 알린다', (tester) async {
      final service = _FakeNotices()..timetableExpired = true;
      await _pump(tester, service, loginCookie: 'JSESSIONID=old');
      expect(find.text('종합강의시간표 공지는 다시 로그인하면 볼 수 있어요'), findsOneWidget);
      // 나머지 공지는 그대로 보인다.
      expect(find.text('부·복수전공 이수신청 안내'), findsOneWidget);
    });
  });

  group('첨부파일 미리보기', () {
    const notice = NoticeItem(
      title: '부·복수전공 이수신청 안내',
      author: '학사팀',
      date: '2026.10.29',
      viewCount: 94,
      tag: NoticeTag.academic,
      detailPath: '/a1',
    );

    Future<void> pumpDetail(
      WidgetTester tester,
      _FakeNotices service,
      Future<void> Function(File) openFile,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: NoticeDetailScreen(
            notice: notice,
            service: service,
            openFile: openFile,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('누르면 첨부를 받아 파일로 저장한 뒤 연다', (tester) async {
      final service = _FakeNotices();
      File? opened;
      await pumpDetail(tester, service, (f) async => opened = f);

      await tester.tap(find.byIcon(Icons.download_rounded).first);
      // 파일 쓰기는 실제 입출력이라, 실제 시간을 흘려보내며 화면도 함께 돌린다.
      for (var i = 0; i < 50 && opened == null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(service.downloadCalls, ['https://x/1']);
      expect(opened!.path, endsWith('붙임 1 안내문.xlsx'));
      final bytes = await tester.runAsync(() => opened!.readAsBytes());
      expect(bytes, [1, 2, 3]);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('로그인이 만료됐으면 다시 로그인하라고 알린다', (tester) async {
      final service = _FakeNotices()
        ..downloadError = const NoticeLoginRequiredException();
      var opened = false;
      await pumpDetail(tester, service, (_) async => opened = true);

      await tester.tap(find.byIcon(Icons.download_rounded).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(opened, isFalse);
      expect(find.text('로그인이 필요해요. 다시 로그인해 주세요.'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });
}
