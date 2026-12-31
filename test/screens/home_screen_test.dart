// 오늘 화면의 수업 장이 오늘 남은 수업 여부에 따라 바뀌는 로직과
// "내 정보" 다이얼로그를 검증한다.
// 실제 네트워크 호출 없이 MyTimetableService 등에 http.testing.MockClient를 주입해서 각 상태로 분기시킨다.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cp949_codec/cp949_codec.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:daejin_app/screens/home/widgets/home_top_icon_button.dart';
import 'package:daejin_app/screens/home_screen.dart';
import 'package:daejin_app/screens/notice/models/notice_item.dart';
import 'package:daejin_app/services/academic_schedule_service.dart';
import 'package:daejin_app/services/notice_service.dart';
import 'package:daejin_app/services/notice_watcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:daejin_app/services/my_timetable_service.dart';
import 'package:daejin_app/services/session_cache.dart';
import 'package:daejin_app/services/student_info_service.dart';
import 'package:daejin_app/services/fakes/fake_cafeteria_menu_service.dart';

/// 내 정보 창 안의 글자(뒤의 나 화면에도 이름이 있다).
Finder _inDialog(String text) =>
    find.descendant(of: find.byType(Dialog), matching: find.text(text));

void main() {
  // 여러 테스트가 같은 jsessionId/wmonid/userId2 값을 재사용하면서 서로 다른
  // mock 응답을 기대한다 — SessionCache는 이 식별자로 캐싱하므로, 테스트마다
  // 비워주지 않으면 앞 테스트의 캐시가 뒤 테스트로 새어 들어간다. 내 시간표는
  // 기기 저장소에도 하루 동안 저장하므로 저장소도 테스트마다 비운다.
  setUp(() {
    SessionCache.clear();
    SharedPreferences.setMockInitialValues({});
  });

  group('남은 시간과 인사말', () {
    // "내 정보"는 이 그룹의 관심사가 아니므로, userId2를 쓰는 테스트마다
    // 실제 네트워크를 타지 않도록 항상 mock StudentInfoService를 주입한다.
    StudentInfoService fakeStudentInfoService() => StudentInfoService(
      client: MockClient((request) async => http.Response('Not Found', 404)),
    );

    // 화요일(weekday=2) 10:00 — estimateCurrentSemester/findCurrentClass가
    // 쓰는 "지금 시각"을 테스트에서 고정하기 위한 값. "화10:00-10:50" 시간표와
    // 매칭된다.
    final matchingNow = DateTime(2026, 10, 6, 10, 0);
    // 같은 화요일이지만 수업 시간(10:00~10:50) 밖이라 매칭되지 않는다 —
    // "현재 수업 없음" 상황을 고정하기 위한 값.
    final gapNow = DateTime(2026, 10, 6, 10, 55);

    List<int> timetableFixtureBytes({String extraRows = ''}) {
      // 실제 응답(table#tTbl)과 같은 10칸: 교과번호/교과목명/분반/이수구분/
      // 학점/담당교수/강의시간/강의실/개설학과/비고.
      final headerRow =
          '<tr><td>교과번호</td><td>교과목명</td><td>분반</td><td>이수구분</td>'
          '<td>학점</td><td>담당교수</td><td>강의시간</td><td>강의실</td>'
          '<td>개설학과</td><td>비고</td></tr>';
      final dataRow =
          '<tr><td>CSE301</td><td>자료구조</td><td>01</td><td>전필</td>'
          '<td>3</td><td>홍길동</td><td>화10:00-10:50</td><td>공학관201</td>'
          '<td>컴퓨터공학과</td><td></td></tr>';
      final html =
          '<html><body><table id="tTbl">$headerRow$dataRow$extraRows</table>'
          '</body></html>';
      return cp949.encode(html);
    }

    testWidgets('세션이 있고 지금 수업 중이면 끝날 때까지 남은 시간과 수업 카드를 보여준다', (tester) async {
      final timetableClient = MockClient(
        (request) async => http.Response.bytes(timetableFixtureBytes(), 200),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            jsessionId: 'JSESSION123',
            wmonid: 'WMONID123',
            userId2: 'REAL_USER_UID',
            myTimetableService: MyTimetableService(client: timetableClient),
            studentInfoService: fakeStudentInfoService(),
            now: () => matchingNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('지금 수업 중'), findsOneWidget);
      expect(find.text('공학관201호, 50분 뒤에 끝나요'), findsOneWidget);
      expect(find.text('시간표를 불러오지 못했어요'), findsNothing);
    });

    testWidgets('다음 수업 강의실 건물을 못 찾으면 걷는 시간을 보여주지 않는다', (tester) async {
      // 9:00 인문학관 → 10:00 공학관201(기본 행) → 10:30 사회과학관.
      // 9:55에는 다음 수업이 10:00 공학관201인데, "공학관"은 건물 목록에 없다.
      const rows =
          '<tr><td>HUM101</td><td>글쓰기</td><td>01</td><td>교필</td>'
          '<td>1</td><td>김교수</td><td>화09:00-09:50</td><td>인문학관101</td>'
          '<td>교양</td><td></td></tr>'
          '<tr><td>SOC201</td><td>사회학개론</td><td>01</td><td>전선</td>'
          '<td>3</td><td>이교수</td><td>화10:30-11:20</td><td>사회과학관202</td>'
          '<td>사회학과</td><td></td></tr>';
      final timetableClient = MockClient(
        (request) async =>
            http.Response.bytes(timetableFixtureBytes(extraRows: rows), 200),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            jsessionId: 'JSESSION123',
            wmonid: 'WMONID123',
            userId2: 'REAL_USER_UID',
            myTimetableService: MyTimetableService(client: timetableClient),
            studentInfoService: fakeStudentInfoService(),
            now: () => DateTime(2026, 10, 6, 9, 55),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('10:00, 공학관201호'), findsOneWidget);
      expect(find.text('길찾기'), findsOneWidget);
      expect(find.textContaining('걸어서'), findsNothing);
    });

    testWidgets('바로 앞 수업 건물에서 다음 수업 건물까지 걸어서 N분을 보여준다', (tester) async {
      const rows =
          '<tr><td>HUM101</td><td>글쓰기</td><td>01</td><td>교필</td>'
          '<td>1</td><td>김교수</td><td>화11:00-11:50</td><td>인문관301</td>'
          '<td>교양</td><td></td></tr>'
          '<tr><td>SOC201</td><td>사회학개론</td><td>01</td><td>전선</td>'
          '<td>3</td><td>이교수</td><td>화12:00-12:50</td><td>사회과학관202</td>'
          '<td>사회학과</td><td></td></tr>';
      final timetableClient = MockClient(
        (request) async =>
            http.Response.bytes(timetableFixtureBytes(extraRows: rows), 200),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            jsessionId: 'JSESSION123',
            wmonid: 'WMONID123',
            userId2: 'REAL_USER_UID',
            myTimetableService: MyTimetableService(client: timetableClient),
            studentInfoService: fakeStudentInfoService(),
            // 11:55 — 11:00 인문관 수업이 끝났고 다음은 12:00 사회과학관 수업.
            now: () => DateTime(2026, 10, 6, 11, 55),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // 캠퍼스 길 데이터(asset) 읽기와 경로 계산은 실제 비동기라 runAsync로 기다린다.
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(seconds: 1));
      });
      await tester.pumpAndSettle();

      expect(find.text('12:00, 사회과학관202호'), findsOneWidget);
      expect(find.textContaining(RegExp(r'걸어서 \d+분, ')), findsOneWidget);
    });

    testWidgets('남은 수업을 차례대로 놓고, 누르면 쉬운 설명이 뜬다', (tester) async {
      const rows =
          '<tr><td>SOC201</td><td>사회학개론</td><td>01</td><td>전선</td>'
          '<td>3</td><td>이교수</td><td>화13:00-14:15</td><td>사회과학관202</td>'
          '<td>사회학과</td><td></td></tr>';
      var now = DateTime(2026, 10, 6, 10, 0);
      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            jsessionId: 'JSESSION123',
            wmonid: 'WMONID123',
            userId2: 'REAL_USER_UID',
            myTimetableService: MyTimetableService(
              client: MockClient(
                (request) async => http.Response.bytes(
                  timetableFixtureBytes(extraRows: rows),
                  200,
                ),
              ),
            ),
            studentInfoService: fakeStudentInfoService(),
            cafeteriaMenuService: FakeCafeteriaMenuService(),
            now: () => now,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getCenter(find.text('자료구조')).dy,
        lessThan(tester.getCenter(find.text('사회학개론')).dy),
      );
      expect(find.text('지금 수업 중'), findsOneWidget);

      await tester.tap(find.text('사회학개론'));
      await tester.pumpAndSettle();
      expect(find.text('3시간 뒤 시작'), findsOneWidget);
      expect(find.text('2층에 있어요'), findsOneWidget);
      expect(find.text('전선 과목이에요'), findsOneWidget);
      expect(find.text('이교수 교수님'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 첫 수업이 끝나면 그 수업은 빠지고 다음 수업이 맨 앞에 온다.
      now = DateTime(2026, 10, 6, 10, 55);
      await tester.pump(const Duration(seconds: 61));
      await tester.pumpAndSettle();
      expect(find.text('지금 수업 중'), findsNothing);
      expect(find.text('자료구조'), findsNothing);
      expect(find.text('2시간 5분 뒤 시작'), findsOneWidget);
    });

    testWidgets('일정이 없으면 없다고, 학사일정을 못 받았으면 못 받았다고 알려 준다', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: HomeScreen(scheduleService: _NoSchedule())),
      );
      await tester.pumpAndSettle();
      expect(find.text('예정된 일정이 없어요'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            key: const ValueKey('failing'),
            scheduleService: _NoSchedule(failing: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('학사일정을 불러오지 못했어요'), findsOneWidget);
    });

    testWidgets(
      '세션이 없으면(jsessionId/wmonid/userId2 중 하나라도 null) 시간표를 못 받았다고 알려 준다',
      (tester) async {
        await tester.pumpWidget(MaterialApp(home: HomeScreen()));
        await tester.pumpAndSettle();

        expect(find.text('시간표를 불러오지 못했어요'), findsOneWidget);
      },
    );

    testWidgets('세션은 있지만 오늘 수업이 모두 끝났으면 그 안내 문구를 보여준다', (tester) async {
      final timetableClient = MockClient(
        (request) async => http.Response.bytes(timetableFixtureBytes(), 200),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            jsessionId: 'JSESSION123',
            wmonid: 'WMONID123',
            userId2: 'REAL_USER_UID',
            myTimetableService: MyTimetableService(client: timetableClient),
            studentInfoService: fakeStudentInfoService(),
            now: () => gapNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('오늘 수업 다 끝났어요!'), findsOneWidget);
    });

    testWidgets('시간표를 받았는데 오늘 수업이 없으면 수업이 없다고 알려 준다', (tester) async {
      final timetableClient = MockClient(
        (request) async => http.Response.bytes(timetableFixtureBytes(), 200),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            jsessionId: 'JSESSION123',
            wmonid: 'WMONID123',
            userId2: 'REAL_USER_UID',
            myTimetableService: MyTimetableService(client: timetableClient),
            studentInfoService: fakeStudentInfoService(),
            // 일요일: 시간표(화요일 수업)에 오늘 수업이 없다. 학생 이름은
            // 못 받았으므로(404) 이름 없이 나온다.
            now: () => DateTime(2026, 10, 11, 10, 0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('오늘은 수업이 없어요'), findsOneWidget);
      expect(find.text('화요일 10:00에\n자료구조 수업이 있어요'), findsOneWidget);
    });

    testWidgets('서비스 호출 중 예외가 발생해도 앱이 죽지 않고 못 받았다고 알려 준다', (tester) async {
      final timetableClient = MockClient(
        (request) async => http.Response('Internal Server Error', 500),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            jsessionId: 'JSESSION123',
            wmonid: 'WMONID123',
            userId2: 'REAL_USER_UID',
            myTimetableService: MyTimetableService(client: timetableClient),
            studentInfoService: fakeStudentInfoService(),
            now: () => matchingNow,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('시간표를 불러오지 못했어요'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('시간이 흐르면 다음 수업까지 남은 시간이 매 분 새로 계산된다', (tester) async {
      // 기본 시간표는 화요일 10:00 자료구조 한 과목이다.
      final timetableClient = MockClient(
        (request) async => http.Response.bytes(timetableFixtureBytes(), 200),
      );
      var now = DateTime(2026, 10, 6, 9, 40);

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            // 세션 캐시가 다른 테스트와 섞이지 않게 이 테스트만의 값을 쓴다.
            jsessionId: 'CLOCK_J',
            wmonid: 'CLOCK_W',
            userId2: 'CLOCK_U',
            myTimetableService: MyTimetableService(client: timetableClient),
            studentInfoService: fakeStudentInfoService(),
            now: () => now,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('20분 뒤 시작'), findsOneWidget);

      // 시각이 흐르고 다음 "분"이 되면 앱을 다시 열지 않아도 화면이 바뀐다.
      now = DateTime(2026, 10, 6, 9, 50);
      await tester.pump(const Duration(seconds: 61));
      expect(find.text('10분 뒤 시작'), findsOneWidget);
      expect(find.text('20분 뒤 시작'), findsNothing);

      now = DateTime(2026, 10, 6, 10, 1);
      await tester.pump(const Duration(seconds: 61));
      await tester.pumpAndSettle();
      expect(find.text('지금 수업 중'), findsOneWidget);
    });
  });

  group('내 정보 다이얼로그', () {
    // StudentInfoService._parse가 찾는 라벨-값 쌍(`td.tr_chrm1_n` 다음
    // 형제 요소)만 최소로 갖춘 고정 응답. department row를 생략해 "일부
    // 필드가 null인 정상 케이스"도 같이 검증한다.
    List<int> studentInfoFixtureBytes({bool includeDepartment = true}) {
      final departmentRow = includeDepartment
          ? '<tr><td class="tr_chrm1_n">학과</td><td>컴퓨터공학과</td></tr>'
          : '';
      final html =
          '<html><body><table>'
          '<tr><td class="tr_chrm1_n">이름</td><td>테스트학생</td></tr>'
          '$departmentRow'
          '<tr><td class="tr_chrm1_n">학년</td><td>2학년</td></tr>'
          '</table></body></html>';
      return cp949.encode(html);
    }

    // 하단 탭 바의 나 탭을 누르고 내 정보 줄을 눌러 다이얼로그를 연다.
    // [settleAfterOpen]은 기본 true. 로딩 중(스피너가 떠 있는) 상태를
    // 검증하는 테스트에서는 false로 넘겨야 한다 — CircularProgressIndicator는
    // 계속 애니메이션 프레임을 요청해서 pumpAndSettle이 끝나지 않는다.
    Future<void> openMyInfoDialog(
      WidgetTester tester, {
      bool settleAfterOpen = true,
    }) async {
      await tester.tap(find.text('전체'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('my-info-card')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('my-info-card')));
      if (settleAfterOpen) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump();
      }
    }

    testWidgets('조회가 끝나기 전에는 로딩 인디케이터를 보여준다', (tester) async {
      final responseCompleter = Completer<http.Response>();
      final mockClient = MockClient((request) => responseCompleter.future);

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            userId2: 'REAL_USER_UID',
            studentInfoService: StudentInfoService(client: mockClient),
            cafeteriaMenuService: FakeCafeteriaMenuService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openMyInfoDialog(tester, settleAfterOpen: false);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      responseCompleter.complete(
        http.Response.bytes(studentInfoFixtureBytes(), 200),
      );
      await tester.pumpAndSettle();

      expect(_inDialog('테스트학생'), findsOneWidget);
    });

    testWidgets('조회 성공 시 실제 이름/학과/학년을 보여주고, 없는 필드는 "정보 없음"으로 보여준다', (
      tester,
    ) async {
      final mockClient = MockClient(
        (request) async => http.Response.bytes(
          studentInfoFixtureBytes(includeDepartment: false),
          200,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            userId2: 'REAL_USER_UID',
            studentInfoService: StudentInfoService(client: mockClient),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openMyInfoDialog(tester);

      expect(_inDialog('테스트학생'), findsOneWidget);
      expect(_inDialog('2학년'), findsOneWidget);
      expect(find.text('정보 없음'), findsOneWidget);
    });

    testWidgets('userId2가 없으면(세션 정보 없음) 재로그인 안내를 보여준다', (tester) async {
      await tester.pumpWidget(MaterialApp(home: HomeScreen()));
      await tester.pumpAndSettle();

      await openMyInfoDialog(tester);

      expect(find.text('로그인 정보를 찾을 수 없어요.\n다시 로그인해 주세요.'), findsOneWidget);
      expect(find.text('로그인 화면으로 이동'), findsOneWidget);
    });

    testWidgets('네트워크 오류 시 재시도 버튼을 보여주고, 재시도가 성공하면 값을 보여준다', (tester) async {
      var callCount = 0;
      final mockClient = MockClient((request) async {
        callCount++;
        if (callCount == 1) {
          throw const SocketException('연결 실패');
        }
        return http.Response.bytes(studentInfoFixtureBytes(), 200);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            userId2: 'REAL_USER_UID',
            studentInfoService: StudentInfoService(client: mockClient),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await openMyInfoDialog(tester);

      expect(find.text('네트워크 연결을 확인해 주세요.'), findsOneWidget);
      expect(find.text('다시 시도'), findsOneWidget);

      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();

      expect(_inDialog('테스트학생'), findsOneWidget);
      expect(find.text('네트워크 연결을 확인해 주세요.'), findsNothing);
    });
  });

  testWidgets('종 아이콘 점은 새 공지가 있을 때만 켜지고, 공지사항을 열면 꺼진다', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final notices = _FakeNotices();
    final watcher = NoticeWatcher(
      service: notices,
      prefs: SharedPreferencesAsync(),
      alert: ({required id, required title, required body}) async {},
    );
    final bell = find.byWidgetPredicate(
      (w) =>
          w is HomeV7IconButton && w.icon == HomeV7IconButton.notificationsIcon,
    );
    bool bellDot() => tester.widget<HomeV7IconButton>(bell).dot;

    await watcher.check(); // 처음 기록: 지금 공지는 모두 본 것
    notices.items = [_notice('새 학사공지'), ...notices.items];

    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(noticeWatcher: watcher)),
    );
    await tester.pumpAndSettle();
    expect(bellDot(), isTrue);

    // 공지사항 화면 안의 목록 조회는 이 테스트의 관심사가 아니라, 화면 전환만
    // 짧게 기다린다(실제 서버를 기다리지 않도록).
    await tester.tap(bell);
    await tester.pump(const Duration(milliseconds: 500));
    expect(bellDot(), isFalse);
    expect(await watcher.hasPending(), isFalse);
  });
  testWidgets('처음 켰을 때도 안 읽은 새 글이 있으면 점이 켜지고, 읽지 않고 돌아오면 다시 켜진다', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final notices = _FakeNotices()
      ..items = [
        NoticeItem(
          title: '게시판 새 글',
          author: '학사팀',
          date: '2026.10.31',
          viewCount: 0,
          tag: NoticeTag.academic,
          isNew: true,
        ),
      ];
    final watcher = NoticeWatcher(
      service: notices,
      prefs: SharedPreferencesAsync(),
      alert: ({required id, required title, required body}) async {},
    );
    final bell = find.byWidgetPredicate(
      (w) =>
          w is HomeV7IconButton && w.icon == HomeV7IconButton.notificationsIcon,
    );
    bool bellDot() => tester.widget<HomeV7IconButton>(bell).dot;

    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(noticeWatcher: watcher)),
    );
    await tester.pumpAndSettle();
    // 처음 확인이라 "새로 들어온 공지"는 없지만 게시판 새 글을 안 읽었다.
    expect(await watcher.hasPending(), isFalse);
    expect(bellDot(), isTrue);

    await tester.tap(bell);
    await tester.pump(const Duration(milliseconds: 500));
    expect(bellDot(), isFalse);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump(const Duration(milliseconds: 500));
    expect(bellDot(), isTrue, reason: '아직 그 글을 열어 보지 않았다');
  });
}

class _NoSchedule implements AcademicScheduleServiceBase {
  _NoSchedule({this.failing = false});
  final bool failing;

  @override
  Future<List<AcademicScheduleItem>> fetchMonth(
    int year,
    int month, {
    bool forceRefresh = false,
  }) async => failing ? throw const AcademicScheduleException('실패') : const [];
}

NoticeItem _notice(String title) => NoticeItem(
  title: title,
  author: '학사팀',
  date: '2026.10.31',
  viewCount: 0,
  tag: NoticeTag.academic,
);

class _FakeNotices implements NoticeServiceBase {
  List<NoticeItem> items = [_notice('기존 공지')];

  @override
  Future<List<NoticeItem>> fetchNotices(
    NoticeBoard board, {
    bool forceRefresh = false,
  }) async => board == NoticeBoard.academic ? items : const [];

  @override
  Future<NoticeDetail> fetchDetail(String detailPath) =>
      throw UnimplementedError();

  @override
  Future<Uint8List> downloadAttachment(String url) =>
      throw UnimplementedError();
}
