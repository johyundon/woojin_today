// 하단 탭 바로 시간표 / 학식 / 일정 / 전체를 서로 오갈 때, 홈으로 튕기지 않고 누른
// 탭의 화면으로 바로 가는지 확인한다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:daejin_app/screens/calendar/models/calendar_event.dart';
import 'package:daejin_app/screens/calendar/services/calendar_event_storage.dart';
import 'package:daejin_app/screens/cafeteria/cafeteria_screen.dart';
import 'package:daejin_app/screens/collection_screen.dart';
import 'package:daejin_app/screens/home/widgets/home_bottom_nav.dart';
import 'package:daejin_app/screens/home_screen.dart';
import 'package:daejin_app/services/fakes/fake_cafeteria_menu_service.dart';
import 'package:daejin_app/widgets/app_card.dart';

Future<void> _openHome(WidgetTester tester) async {
  // 없으면 학사일정 저장분을 읽다가 끝나지 않아 불러오는 표시가 계속 돈다.
  SharedPreferences.setMockInitialValues({});
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: HomeScreen(cafeteriaMenuService: FakeCafeteriaMenuService()),
    ),
  );
  await tester.pumpAndSettle();
}

/// 하단 탭 바의 [label] 탭을 누른다. 화면 안에도 같은 글자(예:전체 제목,
/// "시간표" 카드)가 있어서 탭 바 안에서만 찾는다.
Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(HomeBottomNav), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final path in [
    ['일정'],
    ['시간표', '일정'],
    ['일정', '전체'],
  ]) {
    testWidgets('${path.join(' → ')} 뒤 홈으로 오면 새로 넣은 일정이 보인다', (tester) async {
      await _openHome(tester);
      expect(find.textContaining('새 약속'), findsNothing);
      for (final tab in path) {
        await _tapTab(tester, tab);
        if (tab != '일정') continue;
        final day = DateUtils.dateOnly(
          DateTime.now().add(const Duration(days: 1)),
        );
        await CalendarEventStorage().saveAll([
          CalendarEvent(
            id: 'local-1',
            startDate: day,
            endDate: day,
            label: '내 일정',
            title: '새 약속',
            color: Colors.blue,
          ),
        ]);
      }
      await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
      await tester.pumpAndSettle();
      expect(find.textContaining('새 약속'), findsOneWidget);
    });
  }

  testWidgets('시간표 → 나: 홈이 아니라전체 화면으로 간다', (tester) async {
    await _openHome(tester);

    await _tapTab(tester, '시간표');
    expect(find.byKey(const ValueKey('timetable-more')), findsOneWidget);

    await _tapTab(tester, '전체');
    expect(find.byType(CollectionScreen), findsOneWidget); //전체 화면
    expect(
      find.byKey(const ValueKey('timetable-more')),
      findsNothing,
    ); // 시간표는 걷혀 있다
    expect(tester.takeException(), isNull);
  });

  testWidgets('시간표 → 일정 →전체 → 시간표로 계속 이어서 오갈 수 있다', (tester) async {
    await _openHome(tester);

    await _tapTab(tester, '시간표');
    await _tapTab(tester, '일정');
    expect(
      find.byIcon(Icons.chevron_right_rounded),
      findsOneWidget,
    ); // 캘린더의 달 이동 버튼

    await _tapTab(tester, '전체');
    expect(find.byType(CollectionScreen), findsOneWidget);

    await _tapTab(tester, '시간표');
    expect(find.byKey(const ValueKey('timetable-more')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('탭 화면에서 뒤로가기는 홈으로, 오늘 탭도 홈으로 간다', (tester) async {
    await _openHome(tester);

    // 시간표 → 나로 바꾼 뒤 뒤로가기 → 홈(쌓인 화면이 하나만 남는다).
    await _tapTab(tester, '시간표');
    await _tapTab(tester, '전체');
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    expect(await navigator.maybePop(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(CollectionScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(await navigator.maybePop(), isFalse); // 더 닫을 화면이 없다 = 홈

    //전체 화면의 오늘 탭도 홈으로 돌아간다.
    await _tapTab(tester, '전체');
    await _tapTab(tester, '홈');
    expect(find.byType(CollectionScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('학식 탭에서도 다른 탭으로 바로 가고, 뒤로가기 버튼 대신 탭 바가 있다', (tester) async {
    await _openHome(tester);

    await _tapTab(tester, '학식');
    expect(find.byType(CafeteriaScreen), findsOneWidget);
    expect(find.byType(AppBarButton), findsNothing);

    await _tapTab(tester, '전체');
    expect(find.byType(CafeteriaScreen), findsNothing);
    expect(find.byType(CollectionScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('이미 보고 있는 탭을 다시 눌러도 아무 일도 없다', (tester) async {
    await _openHome(tester);

    await _tapTab(tester, '시간표');
    await _tapTab(tester, '시간표');
    expect(find.byKey(const ValueKey('timetable-more')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
