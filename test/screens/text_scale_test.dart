// 휴대폰 글자 크기를 바꿔도 화면이 깨지지 않는지 확인한다(사용자 제보, 2026-12-23).
// 안드로이드 글자 크기 단계(0.85·1.0·1.15·1.3배)에서 넘치거나 잘리는 글자가 없는지,
// 그보다 크게 키우면 앱은 1.3배에서 멈추는지, 켜 둔 채 바꿔도 되돌아오는지 본다.
// 글자 폭이 실제와 같도록 앱 글꼴(Pretendard)을 읽어서 그린다.

import 'dart:convert';

import 'package:daejin_app/main.dart';
import 'package:daejin_app/screens/cafeteria/cafeteria_screen.dart';
import 'package:daejin_app/screens/cafeteria/models/cafeteria_menu.dart';
import 'package:daejin_app/screens/calendar/calendar_screen.dart';
import 'package:daejin_app/screens/calendar/event_edit_screen.dart';
import 'package:daejin_app/screens/calendar/widgets/time_pick_sheet.dart';
import 'package:daejin_app/screens/campus_map/models/campus_rooms.dart';
import 'package:daejin_app/screens/campus_map/widgets/building_endpoint_sheet.dart';
import 'package:daejin_app/screens/collection_screen.dart';
import 'package:daejin_app/screens/graduation/graduation_credit_screen.dart';
import 'package:daejin_app/screens/graduation/models/graduation_credit.dart';
import 'package:daejin_app/screens/home/rank/department_rank_screen.dart';
import 'package:daejin_app/screens/home/widgets/day_page.dart';
import 'package:daejin_app/screens/home/widgets/meal_page.dart';
import 'package:daejin_app/screens/home_screen.dart';
import 'package:daejin_app/screens/login_privacy_notice.dart';
import 'package:daejin_app/screens/login_screen.dart';
import 'package:daejin_app/screens/mileage/mileage_screen.dart';
import 'package:daejin_app/screens/notice/models/notice_item.dart';
import 'package:daejin_app/screens/notice/notice_screen.dart';
import 'package:daejin_app/screens/onboarding_screen.dart';
import 'package:daejin_app/screens/search/search_screen.dart';
import 'package:daejin_app/screens/student_id_find_screen.dart';
import 'package:daejin_app/screens/student_id_result_screen.dart';
import 'package:daejin_app/screens/timetable/ai_recommend/ai_recommend_result_screen.dart';
import 'package:daejin_app/screens/timetable/models/ai_recommend_answers.dart';
import 'package:daejin_app/screens/timetable/models/planned_course.dart';
import 'package:daejin_app/screens/timetable/widgets/timetable_grid.dart';
import 'package:daejin_app/screens/weather/weather_page.dart';
import 'package:daejin_app/services/academic_schedule_service.dart';
import 'package:daejin_app/services/air_quality_service.dart';
import 'package:daejin_app/services/cafeteria_menu_service.dart';
import 'package:daejin_app/services/fakes/fake_cafeteria_menu_service.dart';
import 'package:daejin_app/services/fakes/fake_my_timetable_service.dart';
import 'package:daejin_app/services/fakes/fake_student_info_service.dart';
import 'package:daejin_app/services/fakes/fake_twin_rank_service.dart';
import 'package:daejin_app/services/graduation_credit_service.dart';
import 'package:daejin_app/services/mileage_service.dart';
import 'package:daejin_app/services/notice_service.dart';
import 'package:daejin_app/services/session_cache.dart';
import 'package:daejin_app/services/weather_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// 안드로이드 설정의 글자 크기 단계.
const _scales = [0.85, 1.0, 1.15, 1.3];

class _Schedule implements AcademicScheduleServiceBase {
  @override
  Future<List<AcademicScheduleItem>> fetchMonth(
    int year,
    int month, {
    bool forceRefresh = false,
  }) async => [
    for (final (from, to, title) in [
      (1, 4, '2학기 수강신청 변경'),
      (14, 15, '왕방축제'),
      (14, 19, '기말시험'),
      (15, 15, '수업평가 참여 기간'),
      (15, 16, '스터디'),
      (15, 17, '졸업 예정자 서류 제출'),
    ])
      AcademicScheduleItem(
        start: DateTime(year, month, from),
        end: DateTime(year, month, to),
        title: title,
      ),
  ];
}

/// 메뉴가 없는 날. 홈 카드에 안내 문구가 나온다.
class _NoMenu implements CafeteriaMenuServiceBase {
  @override
  Future<DailyCafeteriaMenu> fetchMenu(DateTime date) async =>
      throw const CafeteriaMenuException('없음');
}

class _Graduation implements GraduationCreditServiceBase {
  @override
  Future<GraduationCreditSummary> fetchSummary({
    required String userId2,
    bool forceRefresh = false,
  }) async => GraduationCreditSummary(
    totalRequired: 126,
    totalEarned: 107,
    gpa: 3.5,
    gpaMinimum: 2,
    categories: const [
      GraduationCreditCategory(label: '교필', earned: 13, required: 12),
      GraduationCreditCategory(label: '교선', earned: 4, required: 24),
      GraduationCreditCategory(label: '전필', earned: 6, required: 12),
      GraduationCreditCategory(label: '전선', earned: 48, required: 30),
      GraduationCreditCategory(label: '복전', earned: 0, required: 36),
    ],
    areas: const [
      GraduationAreaProgress(label: '1', earned: 2, required: 1),
      GraduationAreaProgress(label: '2', earned: 0, required: 1),
    ],
    rules: const ['안내문'],
    fetchedAt: DateTime(2026, 10, 31),
  );
}

class _Mileage implements MileageServiceBase {
  @override
  Future<MileageStatus> fetchStatus({
    required String userId,
    required String userPwd,
    bool forceRefresh = false,
  }) async => MileageStatus(
    points: 1240,
    sameGradeRank: 12,
    history: const [
      MileageEntry(
        date: '2026-05-01',
        category: '학습역량 강화 지원',
        title: '전공기초학력향상프로그램',
        department: '교수학습지원센터',
        status: '이수',
        points: 50,
      ),
    ],
    fetchedAt: DateTime(2026, 10, 31),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Notices implements NoticeServiceBase {
  @override
  Future<List<NoticeItem>> fetchNotices(
    NoticeBoard board, {
    bool forceRefresh = false,
  }) async => [
    for (final (i, tag) in NoticeTag.values.indexed)
      NoticeItem(
        title: '2026학년도 2학기 안내 $i',
        author: '학사팀',
        date: '2026.11.02',
        viewCount: 10,
        tag: tag,
        detailPath: '/${board.name}/$i',
      ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PlannedCourse _course(String name, String schedule) => PlannedCourse(
  courseCode: name,
  section: '01',
  courseName: name,
  courseType: '전공선택',
  credit: 3,
  targetGrade: '3',
  professor: '홍길동',
  rawSchedule: schedule,
  room: '공학관501',
  enrollmentRatio: '10/30',
);

final _courses = [
  _course('소프트웨어공학', '월09:00-10:30'),
  _course('운영체제', '화13:00-14:30'),
];

Widget _weather() => WeatherPage(
  service: WeatherService(
    client: MockClient(
      (_) async => http.Response(
        jsonEncode({
          'current': {
            'temperature_2m': 14.2,
            'weather_code': 3,
            'precipitation': 0,
            'apparent_temperature': 12.0,
          },
          'hourly': {
            'time': ['2026-10-14T10:00'],
            'temperature_2m': [14.0],
            'weather_code': [3],
          },
          'daily': {
            'time': ['2026-10-14'],
            'temperature_2m_max': [18.0],
            'temperature_2m_min': [7.0],
            'precipitation_sum': [0.0],
            'precipitation_probability_max': [20],
            'weather_code': [3],
          },
        }),
        200,
      ),
    ),
  ),
  airQualityService: AirQualityService(
    client: MockClient(
      (_) async => http.Response('{"current":{"pm10":40.0,"pm2_5":10.0}}', 200),
    ),
  ),
);

final _now = DateTime(2026, 11, 18, 9, 20);

HomeScreen _home([CafeteriaMenuServiceBase? menu]) => HomeScreen(
  jsessionId: 'j',
  wmonid: 'w',
  userId2: 'u',
  myTimetableService: FakeMyTimetableService(),
  studentInfoService: FakeStudentInfoService(),
  cafeteriaMenuService: menu ?? FakeCafeteriaMenuService(),
  scheduleService: _Schedule(),
  now: () => _now,
);

Future<({String userId, String userPwd})?> _account() async =>
    (userId: '20240001', userPwd: 'pw');

final _screens = <String, Widget Function()>{
  '오늘': _home,
  '오늘(학식 없음)': () => _home(_NoMenu()),
  '나': () => const CollectionScreen(),
  '챙길 것': () => CalendarScreen(scheduleService: _Schedule()),
  '일정 수정': () => EventEditScreen(initialDate: DateTime(2026, 12, 24)),
  '학식': () => CafeteriaScreen(service: FakeCafeteriaMenuService()),
  '시간표 격자': () => Scaffold(
    body: TimetableGrid(
      courses: _courses,
      pendingSlot: null,
      viewportHeight: 600,
      onCourseTap: (_) {},
      onEmptyCellTap: (_, _) {},
    ),
  ),
  '시간표 자동 생성 결과': () => AiRecommendResultScreen(
    candidates: [_courses],
    answers: AiRecommendAnswers(),
    onRegenerate: () async => [_courses],
    onConfirm: (_) {},
  ),
  '졸업학점': () => GraduationCreditScreen(userId2: 'u', service: _Graduation()),
  '학과 등수': () => DepartmentRankScreen(
    isDark: true,
    department: '컴퓨터공학전공',
    service: FakeTwinRankService(),
    readCredentials: _account,
    now: () => DateTime(2026, 10, 31),
  ),
  '마일리지': () => MileageScreen(
    service: _Mileage(),
    readCredentials: _account,
    now: () => DateTime(2026, 6, 1),
  ),
  '공지': () => NoticeScreen(service: _Notices()),
  '날씨': _weather,
  '검색': () => SearchScreen(noticeService: _Notices()),
  '로그인': () => const LoginScreen(),
  '온보딩': () => const OnboardingScreen(),
  '학번 찾기': () => const StudentIdFindScreen(),
};

/// 실제 앱과 같은 틀(테마·builder)에 [home]만 바꿔 띄운다.
Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(360 * 3, 780 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    Builder(
      builder: (context) {
        final app = const MyApp().build(context) as MaterialApp;
        return MaterialApp(theme: app.theme, builder: app.builder, home: home);
      },
    ),
  );
  await _settle(tester);
}

/// 계속 도는 애니메이션이 있는 화면이 있어 정해진 시간만 흘려보낸다.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 9));
}

/// 칸 높이가 모자라 아래가 잘린 글자들. 넘침 오류 없이 잘리는 곳을 찾는다.
/// 시간표 블록은 보통 크기에서도 줄 아래 빈 여백이 3쯤 잘리므로(글자는 다 보인다)
/// 그만큼은 봐준다.
List<String> _cutTexts(WidgetTester tester) => [
  for (final p in tester.allRenderObjects.whereType<RenderParagraph>())
    if (p.textSize.height > p.size.height + 3.5) p.text.toPlainText(),
];

void main() {
  setUpAll(() async {
    final loader = FontLoader('Pretendard');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      loader.addFont(rootBundle.load('assets/fonts/Pretendard-$w.otf'));
    }
    await loader.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    SessionCache.clear();
  });

  for (final MapEntry(key: name, value: build) in _screens.entries) {
    for (final scale in _scales) {
      testWidgets('$name: 글자 $scale배에서 넘치거나 잘리지 않는다', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await _pump(tester, build());
        expect(tester.takeException(), isNull);
        expect(_cutTexts(tester), isEmpty);
        await _close(tester);
      });
    }

    testWidgets('$name: 켜 둔 채 글자 크기를 바꿔도 처음 모습으로 돌아온다', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1;
      await _pump(tester, build());
      // 크기 0으로 접힌 글자는 자리가 숫자로 안 나와서 글로 바꿔 비교한다.
      List<String> places() => [
        for (final p in tester.allRenderObjects.whereType<RenderParagraph>())
          '${p.text.toPlainText()} '
              '${MatrixUtils.transformRect(p.getTransformTo(null), Offset.zero & p.size)}',
      ];
      final before = places();
      for (final scale in [1.3, 0.85, 1.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        // 자동으로 넘어가는 카드가 바뀌지 않게 짧게만 흘려보낸다.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 10));
        expect(tester.takeException(), isNull, reason: '$scale배');
        expect(_cutTexts(tester), isEmpty, reason: '$scale배');
      }
      expect(places(), before);
      await _close(tester);
    });
  }

  for (final scale in _scales) {
    testWidgets('시간 고르기 창: 글자 $scale배에서 잘리지 않는다', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      late BuildContext context;
      await _pump(
        tester,
        Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      );
      showTimePickSheet(
        context,
        title: '시작 시간',
        initialTime: const TimeOfDay(hour: 21, minute: 30),
      );
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(_cutTexts(tester), isEmpty);
      await _close(tester);
    });
  }

  testWidgets('오늘 화면 학식 안내 문구는 1.3배에서도 "…"로 줄지 않는다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    await _pump(tester, _home(_NoMenu()));
    // 학식 장이 화면 밖이면 단추를 눌러 연다.
    for (final label in ['아침', '점심', '저녁', '학식']) {
      final pill = find.descendant(
        of: find.byType(DayPager),
        matching: find.text(label),
      );
      if (pill.evaluate().isEmpty) continue;
      await tester.ensureVisible(pill);
      await tester.tap(pill);
      await tester.pump(const Duration(seconds: 1));
    }
    final card = find.descendant(
      of: find.byType(MealPage),
      matching: find.byType(RichText),
    );
    for (final p in tester.renderObjectList<RenderParagraph>(card)) {
      expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
    }
    await _close(tester);
  });

  for (final (setting, inApp) in [(0.85, 0.85), (1.3, 1.3), (2.0, 1.3)]) {
    testWidgets('휴대폰 글자가 $setting배면 앱에서는 $inApp배다', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = setting;
      late TextScaler scaler;
      await _pump(
        tester,
        Builder(
          builder: (context) {
            scaler = MediaQuery.textScalerOf(context);
            return const SizedBox();
          },
        ),
      );
      expect(scaler.scale(10), closeTo(inApp * 10, 0.001));
    });
  }

  testWidgets('로그인 안내의 자세히가 옆 글자와 같은 비율로 커진다', (tester) async {
    Future<double> heightAt(double scale) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(body: PrivacyNotice(onDetails: () {})),
        ),
      );
      return tester.getRect(find.text('자세히')).height;
    }

    final base = await heightAt(1);
    expect(await heightAt(1.3) / base, closeTo(1.3, 0.05));
    expect(await heightAt(0.85) / base, closeTo(0.85, 0.05));
  });

  testWidgets('건물 시트를 끝까지 내려도 1.3배에서 넘치지 않는다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    // 화면이 낮거나 아래 시스템 막대가 있으면 시트가 가장 낮은 높이가 된다.
    await _pump(
      tester,
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 640),
          padding: EdgeInsets.only(bottom: 48),
          textScaler: TextScaler.linear(1.3),
        ),
        child: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: BuildingEndpointSheet(
              buildingName: '체육관',
              rooms: roomsInBuilding('체육관'),
              onClose: () {},
              onSetOrigin: () {},
              onSetDestination: () {},
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.text('체육관'), const Offset(0, 400));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('학번 찾기 결과 화면은 작은 휴대폰 1.3배에서도 넘치지 않는다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    await _pump(
      tester,
      const MediaQuery(
        data: MediaQueryData(
          size: Size(360, 640),
          padding: EdgeInsets.only(top: 24, bottom: 48),
          textScaler: TextScaler.linear(1.3),
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: 640,
            child: StudentIdResultScreen(studentId: '20261234', name: '홍길동'),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('로그인하러 가기').hitTestable(), findsOneWidget);
    await _close(tester);
  });
}
