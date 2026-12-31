// MileageScreen이 실제 서비스(가짜로 대체) 결과를 그리고, 학번·비밀번호 입력,
// 오류, 당겨서 새로고침, 장학 대상자 확인까지 이어지는지 확인한다.

import 'package:daejin_app/screens/mileage/mileage_screen.dart';
import 'package:daejin_app/screens/mileage/models/mileage_models.dart';
import 'package:daejin_app/screens/notice/models/notice_item.dart';
import 'package:daejin_app/screens/notice/notice_detail_screen.dart';
import 'package:daejin_app/services/mileage_service.dart';
import 'package:daejin_app/services/twin_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMileage implements MileageServiceBase {
  _FakeMileage({this.failure, this.history = _history});

  TwinFailure? failure;
  final List<MileageEntry> history;
  final calls = <({String userId, bool forceRefresh})>[];
  final checked = <({String detailPath, String studentId})>[];
  MileageTargetResult targetResult = MileageTargetResult.target;

  static const _history = [
    MileageEntry(
      date: '2026-05-01',
      category: '학습역량 강화 지원',
      title: '전공기초학력향상프로그램',
      department: '교수학습지원센터',
      status: '이수',
      points: 50,
    ),
    MileageEntry(
      date: '2021-03-18',
      category: '학습역량 강화 지원',
      title: '대진웰컴스쿨',
      department: '인성교육팀',
      status: '미이수',
      points: 7.5,
    ),
  ];

  @override
  Future<MileageStatus> fetchStatus({
    required String userId,
    required String userPwd,
    bool forceRefresh = false,
  }) async {
    calls.add((userId: userId, forceRefresh: forceRefresh));
    final f = failure;
    if (f != null) throw TwinException(f, 'fail');
    return MileageStatus(
      points: 1240,
      sameGradeRank: 12,
      history: history,
      fetchedAt: DateTime(2026, 10, 31),
    );
  }

  @override
  Future<List<NoticeItem>> fetchTargetNotices({
    bool forceRefresh = false,
  }) async => const [
    NoticeItem(
      title: '2026학년도 1학기 마일리지장학 대상자 공지',
      author: '학생지원팀',
      date: '2026.03.30',
      viewCount: 120,
      tag: NoticeTag.mileage,
      detailPath: '/bbs/daejin/189/10/artclView.do',
    ),
    NoticeItem(
      title: '2025학년도 2학기 마일리지장학 대상자 공지',
      author: '학생지원팀',
      date: '2025.09.30',
      viewCount: 98,
      tag: NoticeTag.mileage,
      detailPath: '/bbs/daejin/189/8/artclView.do',
    ),
  ];

  @override
  Future<MileageTargetCheck> checkTarget({
    required String detailPath,
    required String studentId,
  }) async {
    checked.add((detailPath: detailPath, studentId: studentId));
    return MileageTargetCheck(
      targetResult,
      rosterIds: ['11110001', for (var i = 0; i < 1199; i++) '${22220000 + i}'],
    );
  }
}

Widget _app(
  _FakeMileage service, {
  ({String userId, String userPwd})? stored = (
    userId: '11110001',
    userPwd: 'pw',
  ),
}) => MaterialApp(
  home: MileageScreen(
    service: service,
    readCredentials: () async => stored,
    // 2026년 1학기(2월 1일 ~ 7월 31일) 안의 날짜로 고정.
    now: () => DateTime(2026, 5, 10),
  ),
);

void main() {
  testWidgets('현재 점수와 초기화 안내, 적립 내역(비교과 이수)을 그리고 누적처럼 보이는 값은 없다', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_FakeMileage()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('마일리지'), findsOneWidget);
    expect(find.text('모은 마일리지'), findsNothing);
    expect(find.text('현재 마일리지'), findsOneWidget);
    expect(find.text('1,240'), findsOneWidget);
    expect(find.text('학기마다 초기화돼요'), findsOneWidget);
    expect(find.text('이번 학기'), findsNothing);

    // 이번 학기(2026년 1학기) 것만 보이고 2021년 내역은 숨긴다.
    expect(find.textContaining('2026년 1학기 적립 내역'), findsOneWidget);
    expect(find.textContaining('1건'), findsOneWidget);
    expect(find.text('전공기초학력향상프로그램'), findsOneWidget);
    expect(find.text('2026.05.01 · 교수학습지원센터'), findsOneWidget);
    expect(find.text('+50'), findsOneWidget);
    expect(find.text('대진웰컴스쿨'), findsNothing);
    expect(find.text('+7.5'), findsNothing);

    expect(find.textContaining('실버까지'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('2,000P'), findsNothing);
  });

  testWidgets('적립 내역이 없으면 안내 문구를 보여준다', (tester) async {
    await tester.pumpWidget(_app(_FakeMileage(history: const [])));
    await tester.pumpAndSettle();
    expect(find.text('적립 내역이 없어요'), findsOneWidget);
    expect(find.textContaining('건'), findsNothing);
  });

  testWidgets('저장된 학번이 없으면 입력받아 조회한다', (tester) async {
    final service = _FakeMileage();
    await tester.pumpWidget(_app(service, stored: null));
    await tester.pumpAndSettle();

    expect(find.text('학번과 비밀번호가 필요해요'), findsOneWidget);
    expect(service.calls, isEmpty);

    await tester.enterText(find.byType(TextField).at(0), '22220002');
    await tester.enterText(find.byType(TextField).at(1), 'pw');
    await tester.tap(find.text('마일리지 보기'));
    await tester.pumpAndSettle();

    expect(service.calls.single.userId, '22220002');
    expect(find.text('1,240'), findsOneWidget);
  });

  testWidgets('입력한 학번·비밀번호가 틀리면 오류와 함께 다시 입력받는다', (tester) async {
    final service = _FakeMileage(failure: TwinFailure.loginFailed);
    await tester.pumpWidget(_app(service, stored: null));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '22220002');
    await tester.enterText(find.byType(TextField).at(1), 'wrong');
    await tester.tap(find.text('마일리지 보기'));
    await tester.pumpAndSettle();

    expect(find.text('학번과 비밀번호가 필요해요'), findsOneWidget);
    expect(find.textContaining('(T-WIN) 로그인에 실패했어요'), findsOneWidget);
  });

  testWidgets('통신이 실패하면 안내와 다시 시도 버튼을 보여준다', (tester) async {
    final service = _FakeMileage(failure: TwinFailure.network);
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();

    expect(find.text('네트워크 연결을 확인해 주세요.'), findsOneWidget);
    service.failure = null;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('1,240'), findsOneWidget);
  });

  testWidgets('당겨서 새로고침하면 캐시를 무시하고 새로 받는다', (tester) async {
    final service = _FakeMileage();
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();

    await tester.fling(find.text('1,240'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(service.calls.map((c) => c.forceRefresh), [false, true]);
  });

  testWidgets('새로고침이 실패해도 보고 있던 점수는 그대로 둔다', (tester) async {
    final service = _FakeMileage();
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();

    service.failure = TwinFailure.network;
    await tester.fling(find.text('1,240'), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('최신 정보를 불러오지 못했어요'), findsOneWidget);
    expect(find.text('1,240'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // 배너가 사라질 때까지
    await tester.pumpAndSettle();
  });

  testWidgets('저장된 비밀번호가 바뀌었으면 학번을 채운 입력 칸을 보여준다', (tester) async {
    final service = _FakeMileage(failure: TwinFailure.loginFailed);
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();

    expect(find.text('학번과 비밀번호가 필요해요'), findsOneWidget);
    expect(find.text('11110001'), findsOneWidget);
  });

  testWidgets('장학 대상자 → 공지 목록 → 대상자 확인 → 명단 보기 · 공지 원문', (tester) async {
    final service = _FakeMileage();
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();

    await tester.tap(find.text('장학 대상자 확인'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('대상자 확인'), findsNWidgets(2));
    expect(find.textContaining('학생지원팀'), findsNWidgets(2));

    await tester.tap(find.text('대상자 확인').first);
    await tester.pumpAndSettle();
    expect(find.text('축하해요! 대상자 명단에 있어요'), findsOneWidget);
    expect(find.text('이번 대상자는 모두 1,200명이에요'), findsOneWidget);
    expect(find.text('공지 원문 보기'), findsOneWidget);
    expect(service.checked.single, (
      detailPath: '/bbs/daejin/189/10/artclView.do',
      studentId: '11110001',
    ));
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    service.targetResult = MileageTargetResult.notTarget;
    await tester.tap(find.text('대상자 확인').last);
    await tester.pumpAndSettle();
    expect(find.text('아쉽게도 대상자 명단에 없어요'), findsOneWidget);

    // "명단 보기"는 실제 명단 학번을 검색과 함께 보여준다.
    await tester.tap(find.text('명단 보기'));
    await tester.pumpAndSettle();
    expect(find.text('명단 (1200명)'), findsOneWidget);
    expect(find.text('11110001'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '22220005');
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(GridView),
        matching: find.text('22220005'),
      ),
      findsOneWidget,
    );
    expect(find.text('11110001'), findsNothing);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    expect(find.text('아쉽게도 대상자 명단에 없어요'), findsOneWidget);

    // "공지 원문 보기"는 결과 창을 닫고 학교 공지 상세 화면으로 간다(목록 조회는
    // 이 테스트의 관심사가 아니라 화면 전환만 짧게 기다린다).
    await tester.tap(find.text('공지 원문 보기'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(NoticeDetailScreen), findsOneWidget);
    expect(find.text('아쉽게도 대상자 명단에 없어요'), findsNothing);
  });

  testWidgets('작은 화면(360w)에서도 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(_FakeMileage()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('학기 기간: 2~7월은 1학기, 8월~다음 해 1월은 2학기', () {
    final may = semesterRangeOf(DateTime(2026, 5, 10));
    expect((may.year, may.semester), (2026, 1));
    expect(may.start, DateTime(2026, 2));
    expect(may.end, DateTime(2026, 8));

    final nov = semesterRangeOf(DateTime(2026, 11, 15));
    expect((nov.year, nov.semester), (2026, 2));
    expect(nov.start, DateTime(2026, 8));
    expect(nov.end, DateTime(2027, 2));

    final jan = semesterRangeOf(DateTime(2027, 1, 20));
    expect((jan.year, jan.semester), (2026, 2));
  });
}
