// 건물을 고르면 뜨는 아래 시트가 건물 이름과 출발지·도착지·닫기를 알려 주는지,
// 길안내 시트가 "경로 보기"를 눌러야 길을 그리게 하는지 확인한다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
