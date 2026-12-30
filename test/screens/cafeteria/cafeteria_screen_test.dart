// 학식 화면이 끼니 단추, 크게 보여 주는 첫 메뉴, 날짜 칩, 식당 탭, 나머지 메뉴를
// 넘치지 않게 그리고, 끼니·날짜·식당 바꾸기가 동작하는지 확인한다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:daejin_app/screens/cafeteria/cafeteria_screen.dart';
import 'package:daejin_app/screens/cafeteria/widgets/cafeteria_venue_tabs.dart';
import 'package:daejin_app/screens/cafeteria/models/cafeteria_menu.dart';
import 'package:daejin_app/services/cafeteria_menu_service.dart';
import 'package:daejin_app/services/fakes/fake_cafeteria_menu_service.dart';

DateTime get _today {
  final t = DateTime.now();
  return DateTime(t.year, t.month, t.day);
}

/// 낮 12시 기준으로 연다. 목데이터는 실제 "오늘"~"모레"에만 메뉴가 있다.
Future<void> _pump(
  WidgetTester tester, {
  double w = 390,
  double h = 844,
}) async {
  tester.view.physicalSize = Size(w * 3, h * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CafeteriaScreen(
        now: _today.add(const Duration(hours: 12)),
        service: FakeCafeteriaMenuService(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 식당 탭 [label](메뉴 줄에도 같은 이름이 있다).
Finder _tab(String label) => find.descendant(
  of: find.byType(CafeteriaVenueTabs),
  matching: find.text(label),
);

/// 반찬 줄. 반찬마다 따로 놓지만 읽어 줄 때는 한 줄이다.
Finder _sides(String text) =>
    find.byWidgetPredicate((w) => w is Semantics && w.properties.label == text);

/// 메뉴 목록(세로 스크롤)에서 [finder]가 보일 때까지 내린다.
Future<void> _scrollTo(WidgetTester tester, Finder finder) =>
    tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .last,
    );

/// 식당 하나를 못 받아 메뉴가 비어 있는 날. 다시 물으면 [next]를 준다.
class _IncompleteService implements CafeteriaMenuServiceBase {
  DailyCafeteriaMenu next = const DailyCafeteriaMenu(incomplete: true);

  @override
  Future<DailyCafeteriaMenu> fetchMenu(DateTime date) async => next;
}

void main() {
  testWidgets('못 받은 식당이 있으면 학식이 없다고 하지 않고 다시 시도하게 한다', (tester) async {
    final service = _IncompleteService();
    await tester.pumpWidget(
      MaterialApp(
        home: CafeteriaScreen(now: _today, service: service),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('학식이 없어요'), findsNothing);
    expect(find.text('일부 식당 메뉴를 불러오지 못했어요'), findsOneWidget);

    service.next = const DailyCafeteriaMenu();
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('오늘은 학식이 없어요!'), findsOneWidget);
  });

  testWidgets('저녁이 끝난 뒤에 열면 홈과 같이 내일 첫 끼니가 나온다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CafeteriaScreen(
          now: _today.add(const Duration(hours: 20)),
          service: _IncompleteService()
            ..next = const DailyCafeteriaMenu(
              breakfast: [
                CafeteriaMenuItem(
                  restaurant: '천원의밥상',
                  dishes: ['콩나물국'],
                  price: 1000,
                ),
              ],
              lunch: [
                CafeteriaMenuItem(
                  restaurant: '일품',
                  dishes: ['돈까스'],
                  price: 5500,
                ),
              ],
            ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final next = DateTime(_today.year, _today.month, _today.day + 1);
    expect(find.text('${next.month}월 ${next.day}일 아침'), findsOneWidget);
  });

  testWidgets('끼니를 고르면 그 끼니의 메뉴가 보인다', (tester) async {
    await _pump(tester);
    expect(find.text('카페'), findsNothing); // 데이터가 없어 숨긴 탭

    // 낮 12시라 점심이 먼저 나온다. 첫 메뉴는 크게, 나머지는 한 줄씩.
    expect(find.text('제육볶음'), findsOneWidget);
    expect(find.text('데일리밥, 학생식당'), findsOneWidget);
    expect(_sides('된장찌개, 잡곡밥, 콩나물무침, 깍두기'), findsOneWidget);
    expect(find.text('일품, 학생식당'), findsOneWidget);

    await tester.tap(find.text('아침'));
    await tester.pump();
    expect(find.text('제육볶음'), findsNothing);
    expect(find.text('천원의밥상, 학생식당'), findsOneWidget);
    expect(find.text('1,000원'), findsOneWidget);

    await tester.tap(find.text('저녁'));
    await tester.pump();
    expect(find.text('치킨가라아게'), findsOneWidget);
    expect(_sides('쌀밥, 미소장국, 샐러드'), findsOneWidget);
    expect(find.text('5,300원'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('날짜 칩에는 주말도 있고, 처음에는 오늘이 왼쪽 끝에 온다', (tester) async {
    await _pump(tester);

    // 오늘 칩이 왼쪽 여백(16) 바로 뒤에 있다(칩 너비 60의 가운데 = 46).
    final todayChip = find.text('${_today.day}');
    expect(todayChip, findsOneWidget);
    expect(tester.getCenter(todayChip).dx, closeTo(46, 1));

    // 오늘부터 일주일 안에는 토·일이 꼭 있다(화면 오른쪽 밖에 미리 그려 둔 칩 포함).
    expect(find.text('토', skipOffstage: false), findsWidgets);
    expect(find.text('일', skipOffstage: false), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('날짜 칩을 누르면 그 날 메뉴로 바뀌고, 메뉴가 없는 날은 "이 날은 학식이 없어요!"가 나온다', (
    tester,
  ) async {
    await _pump(tester);

    // 내일 점심(목데이터 돈카츠락 치즈돈까스).
    final tomorrow = _today.add(const Duration(days: 1));
    await tester.tap(find.text('${tomorrow.day}'));
    await tester.pumpAndSettle();
    expect(find.text('치즈돈까스'), findsOneWidget);
    expect(_sides('쌀밥, 우동국, 양배추샐러드'), findsOneWidget);

    // 어제는 목데이터가 없어 "이 날은 학식이 없어요!"만 나온다.
    final yesterday = _today.subtract(const Duration(days: 1));
    await tester.drag(
      find.text('${tomorrow.day}'),
      const Offset(100, 0),
    ); // 어제 칩이 보이게
    await tester.pumpAndSettle();
    await tester.tap(find.text('${yesterday.day}'));
    await tester.pumpAndSettle();
    expect(find.text('이 날은 학식이 없어요!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('전체에는 교직원식당 메뉴도 식당 이름과 함께 나온다', (tester) async {
    await _pump(tester);

    await _scrollTo(tester, find.text('교직원 일품, 교직원식당'));
    expect(find.text('연어덮밥'), findsOneWidget);
    expect(find.text('유부장국'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('학생식당을 고르면 학생식당 코너 메뉴만 나온다', (tester) async {
    await _pump(tester);
    await tester.tap(_tab('학생식당'));
    await tester.pumpAndSettle();

    for (final corner in ['데일리밥', '일품', '누들송', '파스타랩', '분식당', '덮밥집', '샐러드바']) {
      expect(find.text('$corner, 학생식당'), findsOneWidget);
    }
    expect(find.textContaining('교직원 일품'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('식당을 바꾸면 그 식당 메뉴만 보이고, 그 끼니나 그날 메뉴가 없으면 안내가 나온다', (tester) async {
    await _pump(tester);

    await tester.ensureVisible(_tab('교직원식당'));
    await tester.tap(_tab('교직원식당'));
    await tester.pumpAndSettle();
    expect(find.text('6,500원'), findsOneWidget);
    expect(find.textContaining('데일리밥'), findsNothing);
    // 교직원식당은 점심만 있다.
    await tester.tap(find.text('저녁'));
    await tester.pumpAndSettle();
    expect(find.text('오늘은 저녁 메뉴가 없어요'), findsOneWidget);
    expect(find.text('점심 메뉴 보기'), findsOneWidget);

    // 가짜 데이터에는 생활관식당 메뉴가 없다.
    await tester.ensureVisible(_tab('생활관식당'));
    await tester.tap(_tab('생활관식당'));
    await tester.pumpAndSettle();
    expect(find.text('오늘은 생활관식당 메뉴가 없어요'), findsOneWidget);
    await tester.tap(find.text('전체 식당 보기'));
    await tester.pumpAndSettle();
    expect(find.text('치킨가라아게'), findsOneWidget); // 저녁을 고른 채
    expect(tester.takeException(), isNull);
  });

  testWidgets('지금 끼니에 메뉴가 없으면 메뉴가 있는 끼니를 먼저 보여 준다', (tester) async {
    final service = _IncompleteService()
      ..next = const DailyCafeteriaMenu(
        dinner: [
          CafeteriaMenuItem(restaurant: '가', dishes: ['닭갈비'], price: 5000),
        ],
      );
    await tester.pumpWidget(
      MaterialApp(
        home: CafeteriaScreen(now: _today, service: service),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('닭갈비'), findsOneWidget);
  });

  testWidgets('반찬이 길어도 자르지 않고 전부 보인다', (tester) async {
    // 좁은 화면이라 반찬이 여러 줄로 길어진다.
    await _pump(tester, w: 320);

    final dishes = _sides('된장찌개, 잡곡밥, 콩나물무침, 깍두기');
    expect(dishes, findsOneWidget);
    for (final dish in ['된장찌개,', '잡곡밥,', '콩나물무침,', '깍두기']) {
      final text = find.descendant(of: dishes, matching: find.text(dish));
      expect(text, findsOneWidget);
      expect(tester.widget<Text>(text).maxLines, isNull);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('작은 화면(360x640)에서도 넘치지 않는다', (tester) async {
    await _pump(tester, w: 360, h: 640);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(_tab('교직원식당'));
    await tester.tap(_tab('교직원식당'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('넓은 화면(펼친 듀오)에서는 메뉴를 네 칸으로 놓는다', (tester) async {
    tester.view.physicalSize = const Size(951, 669);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: CafeteriaScreen(
          now: _today.add(const Duration(hours: 12)),
          service: FakeCafeteriaMenuService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final left = tester.getTopLeft(find.text('일품, 학생식당'));
    final right = tester.getTopLeft(find.text('누들송, 학생식당'));
    expect(right.dy, left.dy);
    expect(right.dx, greaterThan(left.dx + 200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('쉬는 날 표시는 메뉴로 세지 않고, 버튼은 다음 평일로 간다', (tester) async {
    final service = _RecordingService(
      const DailyCafeteriaMenu(
        lunch: [
          CafeteriaMenuItem(
            restaurant: '데일리밥',
            dishes: ['*크리스마스*'],
            price: null,
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CafeteriaScreen(
          now: DateTime(2026, 12, 25, 12),
          service: service,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('오늘은 학식이 없어요!'), findsOneWidget);
    expect(find.text('크리스마스'), findsOneWidget);
    expect(find.byType(CafeteriaVenueTabs), findsNothing);

    await tester.tap(find.text('월요일 메뉴 보기')); // 25일은 금요일
    await tester.pumpAndSettle();
    expect(service.dates, [DateTime(2026, 12, 25), DateTime(2026, 12, 28)]);
  });

  testWidgets('메뉴 가짓수와 가장 싼 메뉴를 알려 준다', (tester) async {
    await _pump(tester);
    expect(find.text('메뉴가 9가지 있어요'), findsOneWidget);
    expect(find.text('가장 싼 메뉴는 떡볶이, 4,500원'), findsOneWidget);
    await tester.tap(find.text('아침'));
    await tester.pump();
    expect(find.text('콩나물국, 1,000원'), findsOneWidget);
  });
}

/// 어느 날짜를 물었는지 적어 둔다.
class _RecordingService implements CafeteriaMenuServiceBase {
  _RecordingService(this.menu);
  final DailyCafeteriaMenu menu;
  final dates = <DateTime>[];

  @override
  Future<DailyCafeteriaMenu> fetchMenu(DateTime date) async {
    dates.add(date);
    return menu;
  }
}
