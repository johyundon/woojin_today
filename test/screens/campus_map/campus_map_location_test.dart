// 현재 위치를 못 찾은 이유를 구분해 알리고, 휴대폰 뒤로가기가 길안내부터
// 닫는지 확인한다.
import 'package:daejin_app/screens/campus_map/campus_map_screen.dart';
import 'package:daejin_app/screens/campus_map/models/geo_point.dart';
import 'package:daejin_app/screens/campus_map/services/current_location_service.dart';
import 'package:daejin_app/screens/campus_map/widgets/campus_route_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLocation extends CurrentLocationService {
  const _FakeLocation(this.result);
  final CurrentLocation result;

  @override
  Future<CurrentLocation> current() async => result;
}

Future<void> _open(
  WidgetTester tester,
  CurrentLocation location, {
  String? building,
}) async {
  tester.view.physicalSize = const Size(402, 874);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CampusMapScreen(
                initialSelectedBuilding: building,
                locationService: _FakeLocation(location),
              ),
            ),
          ),
          child: const Text('열기'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  for (final problem in LocationProblem.values) {
    testWidgets('위치를 못 찾으면 이유에 맞게 알린다: ${problem.name}', (tester) async {
      await _open(tester, (point: null, problem: problem));
      await tester.tap(find.byIcon(Icons.gps_fixed_rounded));
      await _settle(tester);
      expect(find.text(locationProblemText(problem).$1), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await _settle(tester);
    });
  }

  testWidgets('학교 밖이면 걷는 시간 대신 거리를 알리고, 뒤로가기는 길안내부터 닫는다', (tester) async {
    const seoul = GeoPoint(lat: 37.5665, lng: 126.978);
    await _open(tester, (point: seoul, problem: null), building: '체육관');
    await tester.tap(find.text('도착지'));
    await _settle(tester);
    expect(find.byType(CampusRouteHeader), findsOneWidget);
    expect(find.textContaining('떨어져 있어요'), findsOneWidget);
    expect(find.text('경로 보기'), findsNothing);

    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(CampusMapScreen), findsOneWidget);
    expect(find.byType(CampusRouteHeader), findsNothing);

    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(CampusMapScreen), findsNothing);
  });
}
