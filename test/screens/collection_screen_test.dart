// 모아보기 화면(Figma "04 모아보기", node 2140:2): 찾기 버튼과 공지 배너 없이
// "자주 찾는 메뉴" 카드와 "모든 메뉴" 목록만 보이고, 예전 "캠퍼스 · 도구" 칸의
// 기능은 목록 아래쪽 줄로 들어가 있다.

import 'package:daejin_app/screens/collection_screen.dart';
import 'package:daejin_app/screens/home/widgets/home_top_icon_button.dart';
import 'package:daejin_app/screens/search/app_features.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('시안대로 구역 제목·버튼이 보이고 찾기 버튼은 숨겨져 있다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CollectionScreen()));
    await tester.pumpAndSettle();

    expect(find.text('자주 찾는 메뉴'), findsOneWidget);
    expect(find.text('모든 메뉴'), findsOneWidget);
    expect(find.text('바로가기'), findsNWidgets(3));
    expect(find.byType(HomeV7IconButton), findsNothing);
    expect(find.text('캠퍼스 · 도구'), findsNothing);

    // 도구는 목록 줄로 한 번씩만 나온다(파일공유는 숨김).
    for (final label in ['날씨', '캠퍼스 지도']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('내 마일리지를 확인해요'), findsOneWidget);
    // "연강"은 캠퍼스 지도와 같은 화면이라 목록에서 뺐다.
    expect(find.text('연강'), findsNothing);
  });

  testWidgets('많이 연 기능이 자주 찾는 메뉴 카드 맨 앞에 온다', (tester) async {
    SharedPreferences.setMockInitialValues({
      'feature_usage_counts': '{"마일리지": 5}',
    });
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CollectionScreen()));
    await tester.pumpAndSettle();

    // 카드 3장: 마일리지, 시간표, 학식(캘린더는 밀려남).
    expect(find.text('바로가기'), findsNWidgets(3));
    final cardX = [
      for (final l in ['마일리지', '시간표', '학식'])
        tester.getTopLeft(find.text(l).first).dx,
    ];
    expect(cardX[0] < cardX[1] && cardX[1] < cardX[2], isTrue);
    // 캘린더는 카드에서 빠지고 하단 탭 글자로만 남는다.
    expect(find.text('캘린더'), findsOneWidget);
  });

  testWidgets('파일공유는 많이 열었던 사람에게도 숨기고, 상담은 예전 이름의 기록까지 이어서 보인다', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'feature_usage_counts': '{"파일공유": 9, "상담 예약": 8}',
    });
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CollectionScreen()));
    await tester.pumpAndSettle();

    expect(find.text('파일공유'), findsNothing);
    expect(find.text('지도교수 상담'), findsWidgets);
    expect(AppFeatures.all, isNot(contains(AppFeatures.fileShare)));
    expect(AppFeatures.all, contains(AppFeatures.advisor));
  });

  testWidgets('넓은 화면(펼친 듀오)에서는 메뉴 카드가 폭을 채우고 목록이 두 줄로 나뉜다', (tester) async {
    tester.view.physicalSize = const Size(951, 669);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CollectionScreen()));
    await tester.pumpAndSettle();

    // 자주 찾는 메뉴 카드 3장이 가로로 밀리지 않고 화면 폭을 나눠 쓴다.
    final cards = find.text('바로가기');
    expect(cards, findsNWidgets(3));
    final lastRight = tester.getTopRight(cards.at(2)).dx;
    expect(lastRight, greaterThan(951 * 0.7));

    // 모든 메뉴 목록은 왼쪽·오른쪽 두 줄로 나뉜다(공지사항은 왼쪽, 캠퍼스 지도는 오른쪽).
    final notice = tester.getTopLeft(find.text('공지사항')).dx;
    final campusMap = tester.getTopLeft(find.text('캠퍼스 지도').last).dx;
    expect(campusMap, greaterThan(notice + 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('아이폰 세로 화면에서는 목록이 한 줄 그대로다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CollectionScreen()));
    await tester.pumpAndSettle();

    final notice = tester.getTopLeft(find.text('공지사항')).dx;
    final mileage = tester.getTopLeft(find.text('마일리지').last).dx;
    expect(mileage, notice);
  });
}
