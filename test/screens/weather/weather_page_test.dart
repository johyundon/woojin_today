import 'dart:convert';

import 'package:daejin_app/screens/collection_screen.dart';
import 'package:daejin_app/screens/weather/weather_page.dart';
import 'package:daejin_app/services/air_quality_service.dart';
import 'package:daejin_app/services/weather_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String _json() => jsonEncode({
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
});

/// 앱을 뒤로 보냈다가 다시 연다.
Future<void> _leaveAndReturn(WidgetTester tester) async {
  for (final state in const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

Widget _page(
  DateTime Function() now,
  Future<http.Response> Function() respond,
) => MaterialApp(
  theme: ThemeData(fontFamily: 'Pretendard'),
  home: WeatherPage(
    now: now,
    service: WeatherService(client: MockClient((_) => respond())),
    airQualityService: AirQualityService(
      client: MockClient((_) async => http.Response('', 500)),
    ),
  ),
);

void main() {
  testWidgets('앱으로 돌아왔을 때 10분이 지났으면 새로 받고, 다음 날 못 받으면 어제 날씨를 치운다', (
    tester,
  ) async {
    var now = DateTime(2026, 10, 14, 10);
    var calls = 0;
    var fail = false;
    await tester.pumpWidget(
      _page(() => now, () async {
        calls++;
        return http.Response(_json(), fail ? 500 : 200);
      }),
    );
    await tester.pumpAndSettle();
    expect(calls, 1);

    now = DateTime(2026, 10, 14, 10, 9);
    await _leaveAndReturn(tester);
    expect(calls, 1);

    now = DateTime(2026, 10, 14, 10, 10);
    await _leaveAndReturn(tester);
    expect(calls, 2);

    // 같은 날 못 받으면 아까 날씨를 그대로 둔다.
    fail = true;
    now = DateTime(2026, 10, 14, 11);
    await _leaveAndReturn(tester);
    expect(calls, 3);
    expect(find.text('오늘 학교 날씨'), findsOneWidget);

    now = DateTime(2026, 10, 15, 9);
    await _leaveAndReturn(tester);
    expect(find.text('오늘 학교 날씨'), findsNothing);
    expect(find.text('날씨를 불러오지 못했어요'), findsOneWidget);
  });

  testWidgets('예보에 빈칸이 있으면 그 칸만 "-"로 둔다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 1200 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final json = jsonDecode(_json()) as Map<String, dynamic>;
    for (final (part, time) in [
      ('daily', '2026-10-15'),
      ('hourly', '2026-10-14T11:00'),
    ]) {
      final columns = json[part] as Map<String, dynamic>;
      for (final key in columns.keys) {
        columns[key] = [
          ...columns[key] as List<dynamic>,
          key == 'time' ? time : null,
        ];
      }
    }
    await tester.pumpWidget(
      _page(
        () => DateTime(2026, 10, 14, 10),
        () async => http.Response(jsonEncode(json), 200),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('내일'), findsOneWidget);
    expect(find.text('-  /  -'), findsOneWidget);
    expect(find.text('7°  /  18°'), findsOneWidget);
  });

  testWidgets('조회 성공하면 날씨 화면이 뜬다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final service = WeatherService(
      client: MockClient((_) async => http.Response(_json(), 200)),
    );
    final air = AirQualityService(
      client: MockClient(
        (_) async =>
            http.Response('{"current":{"pm10":40.0,"pm2_5":10.0}}', 200),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: WeatherPage(service: service, airQualityService: air),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('오늘 학교 날씨'), findsOneWidget);
    expect(find.text('20%'), findsNWidgets(2)); // 확률 칸과 일주일 날씨의 오늘
    expect(find.text('보통'), findsOneWidget); // PM10 40 → 보통
    expect(find.textContaining('Open-Meteo.com'), findsOneWidget);
    expect(find.text('CC BY 4.0'), findsOneWidget);
  });

  testWidgets('미세먼지 조회가 실패해도 날씨 화면은 뜬다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final service = WeatherService(
      client: MockClient((_) async => http.Response(_json(), 200)),
    );
    final air = AirQualityService(
      client: MockClient((_) async => http.Response('', 500)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: WeatherPage(service: service, airQualityService: air),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('오늘 학교 날씨'), findsOneWidget);
    expect(find.text('-'), findsOneWidget);
  });

  testWidgets('조회 실패하면 안내와 다시 시도 버튼이 뜬다', (tester) async {
    final service = WeatherService(
      client: MockClient((_) async => http.Response('', 500)),
    );
    await tester.pumpWidget(MaterialApp(home: WeatherPage(service: service)));
    await tester.pumpAndSettle();

    expect(find.text('날씨를 불러오지 못했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
  });

  testWidgets('모아보기의 날씨 항목을 누르면 날씨 화면으로 이동한다', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CollectionScreen()));
    await tester.pumpAndSettle();

    // 날씨 줄은 "모든 메뉴" 목록 아래쪽이라 먼저 보이게 스크롤한다.
    await tester.ensureVisible(find.text('날씨'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('날씨'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(WeatherPage), findsOneWidget);
    // 실제 네트워크 요청이 걸려 있으므로 정리를 위해 화면을 닫는다.
    await tester.pumpWidget(const SizedBox());
  });
}
