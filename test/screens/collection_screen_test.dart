// 전체 화면(모아보기와 MY를 합친 화면): 내 정보 카드, 쓰임새별 기능 묶음,
// 이용약관·로그아웃이 보이고 눌리는지 확인한다.

import 'package:daejin_app/screens/collection_screen.dart';
import 'package:daejin_app/screens/home/widgets/home_top_icon_button.dart';
import 'package:daejin_app/screens/home_screen.dart';
import 'package:daejin_app/screens/login_screen.dart';
import 'package:daejin_app/screens/search/app_features.dart';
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

    final inTabs = [AppFeatures.timetable, AppFeatures.calendar];
    for (final feature in AppFeatures.all) {
      if (inTabs.contains(feature)) continue;
      expect(find.text(feature.label), findsOneWidget, reason: feature.label);
    }
    expect(find.text('파일공유'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('내 정보는 늦게 받아 와도 카드에 나온다', (tester) async {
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
      await tester.tap(find.text(label));
    }
    expect(calls, ['검색', '내 정보', '이용약관', '로그아웃']);
  });

  testWidgets('로그아웃은 한 번 더 묻고, 취소하면 그대로 있다', (tester) async {
    await _pump(tester, const HomeScreen());
    await tester.tap(find.text('전체'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    expect(find.text('로그아웃할까요?'), findsOneWidget);

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.byType(CollectionScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('넓은 화면(펼친 듀오)에서는 두 묶음이 나란히 보인다', (tester) async {
    await _pump(tester, const CollectionScreen(), size: const Size(951, 669));
    final left = tester.getTopLeft(find.text('매일 써요'));
    final right = tester.getTopLeft(find.text('내 학점과 상담'));
    expect(right.dy, left.dy);
    expect(right.dx, greaterThan(left.dx + 300));
    expect(tester.takeException(), isNull);
  });
}
