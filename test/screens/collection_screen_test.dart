// 나 화면: 졸업까지 남은 학점, 다른 탭에 없는 기능, 내 정보, 이용약관·로그아웃이 보이고 눌리는지 확인한다.

import 'package:daejin_app/screens/collection_screen.dart';
import 'package:daejin_app/screens/graduation/models/graduation_credit.dart';
import 'package:daejin_app/screens/home/widgets/home_top_icon_button.dart';
import 'package:daejin_app/screens/home_screen.dart';
import 'package:daejin_app/screens/login_screen.dart';
import 'package:daejin_app/screens/search/app_features.dart';
import 'package:daejin_app/services/graduation_credit_service.dart';
import 'package:daejin_app/services/student_info_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('탭에 없는 기능이 한 번씩만 보이고, 숨긴 파일공유는 없다', (tester) async {
    await _pump(tester, const CollectionScreen());

    final inTabs = [
      AppFeatures.timetable,
      AppFeatures.cafeteria,
      AppFeatures.calendar,
    ];
    for (final feature in AppFeatures.all) {
      if (inTabs.contains(feature)) continue;
      expect(find.text(feature.label), findsOneWidget, reason: feature.label);
    }
    expect(find.text('파일공유'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('내 정보는 늦게 받아 와도 나온다', (tester) async {
    final student = ValueNotifier<StudentInfoResponse?>(null);
    addTearDown(student.dispose);
    await _pump(tester, CollectionScreen(student: student));
    expect(find.text('내 정보'), findsOneWidget);

    student.value = const StudentInfoResponse(
      name: '홍길동',
      department: '컴퓨터공학과',
      grade: '1학년',
    );
    await tester.pump();
    expect(find.text('홍길동'), findsOneWidget);
    expect(find.text('컴퓨터공학과 1학년'), findsOneWidget);
  });

  testWidgets('검색·내 정보·이용약관·로그아웃을 누르면 각각 불린다', (tester) async {
    final calls = <String>[];
    await _pump(
      tester,
      CollectionScreen(
        onSearch: () => calls.add('검색'),
        onMyInfo: () => calls.add('내 정보'),
        onTerms: () => calls.add('이용약관'),
        onLogout: () => calls.add('로그아웃'),
      ),
    );
    await tester.tap(find.byType(HomeV7IconButton));
    for (final label in ['내 정보', '이용약관', '로그아웃']) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
    }
    expect(calls, ['검색', '내 정보', '이용약관', '로그아웃']);
  });

  testWidgets('로그아웃은 한 번 더 묻고, 취소하면 그대로 있다', (tester) async {
    await _pump(tester, const HomeScreen());
    await tester.tap(find.text('전체'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('로그아웃'));
    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    expect(find.text('로그아웃할까요?'), findsOneWidget);

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.byType(CollectionScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('넓은 화면(펼친 듀오)에서는 줄이 두 칸으로 나란히 보인다', (tester) async {
    await _pump(tester, const CollectionScreen(), size: const Size(951, 669));
    final left = tester.getTopLeft(find.text('캠퍼스 지도'));
    final right = tester.getTopLeft(find.text('졸업학점'));
    expect(right.dy, left.dy);
    expect(right.dx, greaterThan(left.dx + 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('졸업까지 남은 학점과 구분별 막대를 보여준다', (tester) async {
    final service = _Credit();
    await _pump(
      tester,
      CollectionScreen(userId2: 'u1', creditService: service),
    );
    expect(find.text('109학점 남았어요'), findsOneWidget);
    expect(find.text('126학점 중 17학점'), findsOneWidget);
    expect(find.text('주전공'), findsOneWidget);
    expect(find.text('6 / 60'), findsOneWidget);
    expect(find.text('11 / 45'), findsOneWidget);
    expect(find.text('54학점 남음'), findsOneWidget);
    expect(find.text('34학점 남음'), findsOneWidget);
  });

  testWidgets('총 학점이 찼어도 전공이 모자라면 다 채웠다고 하지 않는다', (tester) async {
    Future<void> open(int major) => _pump(
      tester,
      CollectionScreen(
        key: UniqueKey(),
        userId2: 'u3',
        creditService: _Credit(total: 127, major: major),
      ),
    );
    await open(51);
    expect(find.text('주전공에서'), findsOneWidget);
    expect(find.text('9학점 남았어요'), findsOneWidget);
    expect(find.text('모두 채웠어요'), findsNothing);
  });

  testWidgets('졸업학점을 못 받으면 값을 지어내지 않고, 바로 다시 열어도 또 묻지 않는다', (tester) async {
    final service = _Credit(fail: true);
    for (var i = 0; i < 2; i++) {
      await _pump(
        tester,
        CollectionScreen(
          key: UniqueKey(),
          userId2: 'u2',
          creditService: service,
        ),
      );
      expect(find.text('몇 학점 남았을까요?'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    }
    expect(service.calls, 1);
  });
}

class _Credit implements GraduationCreditServiceBase {
  _Credit({this.fail = false, this.total = 17, this.major = 6});

  final int total;
  final int major;
  final bool fail;
  int calls = 0;

  @override
  Future<GraduationCreditSummary> fetchSummary({
    required String userId2,
    bool forceRefresh = false,
  }) async {
    calls++;
    if (fail) throw const GraduationCreditNetworkException('x');
    return GraduationCreditSummary(
      totalRequired: 126,
      totalEarned: total,
      fetchedAt: DateTime(2026),
      categories: [
        GraduationCreditCategory(
          label: '교필',
          earned: total > 17 ? 15 : 9,
          required: 15,
        ),
        GraduationCreditCategory(
          label: '교선',
          earned: total > 17 ? 32 : 2,
          required: 30,
        ),
        GraduationCreditCategory(label: '전선', earned: major, required: 60),
      ],
    );
  }
}
