import 'package:daejin_app/screens/campus_map/campus_map_screen.dart';
import 'package:daejin_app/screens/campus_map/widgets/building_endpoint_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 검색 화면에서 건물을 고르면 키보드가 내려가는 동안 지도 화면에도 키보드
  // 높이가 전해진다. 지도 화면이 그만큼 줄었다 늘면 아래 시트가 위로 솟았다
  // 내려오고 지도도 따라 흔들렸다(2026-12-10).
  testWidgets('키보드가 떠 있어도 지도 화면 시트 자리가 그대로다', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<double> sheetTop({required double keyboard}) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(402, 874),
            viewInsets: EdgeInsets.only(bottom: keyboard),
          ),
          child: const MaterialApp(
            home: CampusMapScreen(initialSelectedBuilding: '공대 다동'),
          ),
        ),
      );
      await tester.pump();
      return tester.getTopLeft(find.byType(BuildingEndpointSheet)).dy;
    }

    final withoutKeyboard = await sheetTop(keyboard: 0);
    final withKeyboard = await sheetTop(keyboard: 336);
    expect(withKeyboard, withoutKeyboard);
  });

  // 시간표 "강의실 위치 보기"로 들어오면(강의실 번호를 함께 넘김) 찾는
  // 강의실 칸이 보이고, 검색·지도에서 건물만 골라 들어오면 그대로다.
  testWidgets('강의실 번호를 받고 들어올 때만 찾는 강의실 칸이 보인다', (tester) async {
    Future<void> open(CampusMapScreen screen) async {
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.pump();
    }

    await open(
      const CampusMapScreen(
        initialSelectedBuilding: '인문학관',
        initialRoomCodes: {'인316'},
      ),
    );
    expect(find.text('찾는 강의실'), findsOneWidget);
    expect(find.byKey(const ValueKey('highlighted-room-인316')), findsOneWidget);

    await open(const CampusMapScreen(initialSelectedBuilding: '인문학관'));
    expect(find.text('찾는 강의실'), findsNothing);
  });
}
