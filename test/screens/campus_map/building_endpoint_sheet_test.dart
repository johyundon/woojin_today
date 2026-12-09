// 건물을 고르면 뜨는 아래 시트가 건물 이름과 출발지·도착지·닫기를 알려 주는지,
// 길안내 시트가 "경로 보기"를 눌러야 길을 그리게 하는지 확인한다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:daejin_app/screens/campus_map/models/campus_rooms.dart';
import 'package:daejin_app/screens/campus_map/widgets/building_endpoint_sheet.dart';

void main() {
  testWidgets('건물 이름이 보이고 출발지·도착지·닫기를 누르면 알려 준다', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BuildingEndpointSheet(
            buildingName: '인문관',
            onClose: () => taps.add('close'),
            onSetOrigin: () => taps.add('origin'),
            onSetDestination: () => taps.add('destination'),
          ),
        ),
      ),
    );

    expect(find.text('인문관'), findsOneWidget);

    await tester.tap(find.text('출발지'));
    await tester.tap(find.text('도착지'));
    await tester.tap(find.bySemanticsLabel('닫기'));
    await tester.pumpAndSettle();
    expect(taps, ['origin', 'destination', 'close']);
  });

  testWidgets('강의실이 있으면 개수와 층별 강의실 목록이 보이고, 없으면 숨긴다', (tester) async {
    Future<void> pump(String name) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: BuildingEndpointSheet(
              buildingName: name,
              rooms: roomsInBuilding(name),
              onClose: () {},
              onSetOrigin: () {},
              onSetDestination: () {},
            ),
          ),
        ),
      ),
    );

    await pump('체육관');
    expect(find.text('강의실 4개'), findsOneWidget);
    expect(find.text('2층'), findsOneWidget);
    expect(find.text('체237', skipOffstage: false), findsOneWidget);
    expect(find.text('스포츠과학측정실및실험실', skipOffstage: false), findsOneWidget);

    await pump('본관');
    expect(find.byKey(const ValueKey('building-room-list')), findsNothing);
    expect(find.text('출발지'), findsOneWidget);
  });

  testWidgets('길안내 시트: 도착지가 없으면 경로 보기가 눌리지 않고 초기화·길 안내는 없다', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RouteSummarySheet(
            title: '학생회관',
            subtitle: '도착지를 골라 주세요',
            onClose: () => taps.add('close'),
            showButton: true,
            onShowRoute: null,
          ),
        ),
      ),
    );

    expect(find.text('도착지를 골라 주세요'), findsOneWidget);
    expect(find.text('초기화'), findsNothing);
    expect(find.text('길 안내'), findsNothing);
    await tester.tap(find.text('경로 보기'));
    await tester.pumpAndSettle();
    expect(taps, isEmpty);
  });

  testWidgets('길안내 시트: 둘 다 정하면 경로 보기를 눌러야 알려 준다', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RouteSummarySheet(
            title: '인문학관',
            subtitle: '학생회관에서 출발',
            onClose: () {},
            showButton: true,
            onShowRoute: () => taps.add('show'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('경로 보기'));
    await tester.pumpAndSettle();
    expect(taps, ['show']);
  });

  testWidgets('길안내 시트: 길을 그린 뒤엔 걸어서 N분 · Nm만 있고 버튼이 없다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RouteSummarySheet(
            title: '인문학관',
            subtitle: '걸어서 6분 · 420m',
            onClose: () {},
            showButton: false,
            onShowRoute: () {},
          ),
        ),
      ),
    );

    expect(find.text('걸어서 6분 · 420m'), findsOneWidget);
    expect(find.text('경로 보기'), findsNothing);
  });

  group('강의실 있는 건물 시트를 끌어 올리고 내린다(시간표 시트처럼)', () {
    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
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

    double sheetHeight(WidgetTester tester) =>
        tester.getSize(find.byType(BuildingEndpointSheet)).height;
    final list = find.byKey(const ValueKey('building-room-list'));

    testWidgets('처음엔 화면 절반 높이로 연다', (tester) async {
      await pump(tester);
      final screen =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      expect(sheetHeight(tester), closeTo(screen * 0.5, 1));
      expect(list, findsOneWidget);
    });

    testWidgets('위로 끌면 90%, 아래로 끌면 25%에 멈추고 목록은 숨긴다', (tester) async {
      await pump(tester);
      final screen =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;

      await tester.drag(find.text('체육관'), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(sheetHeight(tester), closeTo(screen * 0.9, 1));

      await tester.drag(find.text('체육관'), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(sheetHeight(tester), lessThan(screen * 0.5));
      expect(list, findsNothing);
      expect(find.text('출발지'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  test('손을 떼면 가까운 멈춤 높이, 빠르게 튕기면 그 방향 다음 높이', () {
    const stops = BuildingEndpointSheet.sheetStops;
    expect(stops, [0.25, 0.5, 0.9]);
    expect(snapSheetFraction(stops, 0.6, 0), 0.5);
    expect(snapSheetFraction(stops, 0.8, 0), 0.9);
    expect(snapSheetFraction(stops, 0.52, -800), 0.9);
    expect(snapSheetFraction(stops, 0.48, 800), 0.25);
  });
}
