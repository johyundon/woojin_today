import 'package:daejin_app/screens/weather/weather_screen.dart';
import 'package:daejin_app/services/air_quality_service.dart';
import 'package:daejin_app/services/weather_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

WeatherResponse _weather({int rainProbability = 20}) {
  final hourly = [
    for (var h = 0; h < 24; h++)
      HourlyWeather(
        time: '2026-10-14T${h.toString().padLeft(2, '0')}:00',
        temperature: 10.0 + h / 2,
        weatherCode: 3,
        precipitationProbability: rainProbability,
      ),
  ];
  return WeatherResponse(
    currentTemp: 14.2,
    currentWeatherCode: 3,
    currentPrecipitation: 0,
    currentApparentTemp: 12.1,
    hourly: hourly,
    daily: [
      DailyWeather(
        date: '2026-10-14',
        tempMax: 18,
        tempMin: 7,
        precipitationSum: 0,
        precipitationProbabilityMax: rainProbability,
        weatherCode: 3,
      ),
    ],
  );
}

Future<void> _pump(
  WidgetTester tester,
  WeatherResponse weather, {
  AirQuality? air,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: WeatherScreen(
        weather: weather,
        airQuality: air,
        now: DateTime(2026, 10, 14, 10),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    // 테스트 기본 글꼴은 글자가 넓어 실제로는 안 넘치는 곳도 넘친다.
    final loader = FontLoader('Pretendard');
    for (final w in ['Medium', 'SemiBold', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/Pretendard-$w.otf'));
    }
    await loader.load();
  });

  testWidgets('미세먼지 값이 없으면 "-"로 보인다', (tester) async {
    await _pump(tester, _weather());
    expect(find.text('-'), findsOneWidget);
  });

  testWidgets('현재 기온/최고·최저·체감/시간대가 보인다', (tester) async {
    await _pump(tester, _weather(), air: const AirQuality(pm10: 20, pm25: 8));

    expect(tester.takeException(), isNull);
    expect(find.text('오늘 학교 날씨'), findsOneWidget);
    expect(find.text('14'), findsWidgets); // 숫자와 "°"는 따로 그린다
    expect(find.text('포천 선단동 · 구름 많음'), findsOneWidget);
    expect(find.text('최고 18° · 최저 7° · 체감 12°'), findsOneWidget);
    expect(find.text('20%'), findsNWidgets(2)); // 확률 칸과 일주일 날씨의 오늘
    expect(find.text('미세먼지'), findsOneWidget);
    expect(find.text('좋음'), findsOneWidget);
    // 10시 기준 +1,+2,+3,+5,+8시간 = 11/12/13/15/18시
    for (final label in ['지금', '11시', '12시', '13시', '15시', '18시']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('저녁 기온이 쌀쌀하면 겉옷, 비 확률이 높으면 우산을 권한다', (tester) async {
    await _pump(tester, _weather());
    expect(find.text('저녁엔 19°, 겉옷 챙기세요!'), findsNothing); // 18시=19°라 쌀쌀 아님
    expect(find.text('저녁에도 19°, 가볍게 입어도 돼요!'), findsOneWidget);

    await _pump(tester, _weather(rainProbability: 70));
    await tester.pump();
    expect(find.text('비 올 확률 70%, 우산 챙기세요!'), findsOneWidget);
  });

  testWidgets('새벽에 지나간 비 예보는 빼고 지금부터 남은 시간의 비 확률만 보여준다', (tester) async {
    // 실제 12-03 예보와 같은 모양: 새벽 5~6시 100%, 오후 3시부터 0%.
    const rainByHour = [
      29, 46, 66, 82, 94, 100, 100, 82, 54, 33, 28, 30, //
      29, 20, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ];
    final weather = WeatherResponse(
      currentTemp: 6,
      currentWeatherCode: 0,
      currentPrecipitation: 0,
      hourly: [
        for (var h = 0; h < 24; h++)
          HourlyWeather(
            time: '2026-12-03T${h.toString().padLeft(2, '0')}:00',
            temperature: 5,
            weatherCode: 0,
            precipitationProbability: rainByHour[h],
          ),
      ],
      daily: const [
        DailyWeather(
          date: '2026-12-03',
          tempMax: 8,
          tempMin: 1,
          precipitationSum: 12.8,
          precipitationProbabilityMax: 100,
          weatherCode: 63,
        ),
      ],
    );

    Future<void> pumpAt(int hour) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: WeatherScreen(
            key: ValueKey(hour),
            weather: weather,
            now: DateTime(2026, 12, 3, hour),
          ),
        ),
      );
    }

    // 오후 4시: 남은 시간은 모두 0%라 우산 안내가 없다.
    await pumpAt(16);
    expect(find.text('0%'), findsNWidgets(2)); // 일주일 날씨의 오늘도 같다
    expect(find.textContaining('우산'), findsNothing);

    // 아침 7시: 남은 시간 중 가장 높은 값은 7시의 82%.
    await pumpAt(7);
    expect(find.text('82%'), findsNWidgets(2));
    expect(find.text('비 올 확률 82%, 우산 챙기세요!'), findsOneWidget);
  });

  testWidgets('맨 아래에 오늘부터 7일 날씨가 보이고, 좁은 폭·큰 글씨에도 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 1600 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final today = _weather();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Pretendard'),
        home: WeatherScreen(
          weather: WeatherResponse(
            currentTemp: today.currentTemp,
            currentWeatherCode: today.currentWeatherCode,
            currentPrecipitation: 0,
            hourly: today.hourly,
            daily: [
              today.daily.first,
              for (var d = 15; d <= 20; d++)
                DailyWeather(
                  date: '2026-10-$d',
                  tempMax: -10,
                  tempMin: -17,
                  precipitationSum: 0,
                  precipitationProbabilityMax: 100,
                  weatherCode: 73,
                ),
            ],
          ),
          now: DateTime(2026, 10, 14, 10),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    // 2026년 10월 14일은 수요일이다.
    for (final label in ['오늘', '내일', '금요일', '토요일', '일요일', '월요일', '화요일']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('100%'), findsNWidgets(6));
    for (final text in ['100%', '-17°  /  -10°']) {
      final height = tester.getSize(find.text(text).first).height;
      expect(height, lessThan(30), reason: '$text가 한 줄에 들어간다');
    }
    expect(find.text('-17°  /  -10°'), findsNWidgets(6));
  });

  group('눈과 비 문구', () {
    /// 저녁 시간대(17~23시)를 [evening]의 (날씨 코드, 기온)으로 채운 날.
    Future<void> pumpEvening(
      WidgetTester tester,
      List<(int, double)> evening, {
      int probability = 74,
    }) async {
      tester.view.physicalSize = const Size(320 * 3, 1600 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final base = _weather();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Pretendard'),
          home: WeatherScreen(
            weather: WeatherResponse(
              currentTemp: -5,
              currentWeatherCode: 2,
              currentPrecipitation: 0,
              hourly: [
                // 이미 지나간 새벽 비는 문구에 영향을 주지 않는다.
                const HourlyWeather(
                  time: '2026-10-14T05:00',
                  temperature: 3,
                  weatherCode: 61,
                  precipitationProbability: 90,
                ),
                for (final (i, (code, temp)) in evening.indexed)
                  HourlyWeather(
                    time: '2026-10-14T${17 + i}:00',
                    temperature: temp,
                    weatherCode: code,
                    precipitationProbability: probability,
                  ),
              ],
              daily: base.daily,
            ),
            now: DateTime(2026, 10, 14, 16),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }

    testWidgets('눈 예보면 눈이라고 하고 미끄럼을 알린다', (tester) async {
      await pumpEvening(tester, [(71, -5), (86, -5), (3, -4)]);
      expect(find.text('눈 올 확률'), findsOneWidget);
      expect(find.text('눈 올 확률 74%, 미끄럼 조심하세요!'), findsOneWidget);
      expect(find.textContaining('비 올'), findsNothing);
    });

    testWidgets('그림은 흐림이어도 영하에 확률이 높으면 눈으로 본다', (tester) async {
      await pumpEvening(tester, [(3, -4)]);
      expect(find.text('눈 올 확률'), findsOneWidget);
    });

    testWidgets('비 예보면 지금처럼 비와 우산을 알린다', (tester) async {
      await pumpEvening(tester, [(61, 4), (3, 4)]);
      expect(find.text('비 올 확률'), findsOneWidget);
      expect(find.text('비 올 확률 74%, 우산 챙기세요!'), findsOneWidget);
    });

    testWidgets('비와 눈이 다 있으면 둘 다 알린다', (tester) async {
      await pumpEvening(tester, [(61, 2), (71, -1)]);
      expect(find.text('비·눈 올 확률'), findsOneWidget);
      expect(find.text('비·눈 올 확률 74%, 우산 챙기세요!'), findsOneWidget);
    });

    testWidgets('영하여도 비나 눈 소식이 없으면 비 올 확률로 둔다', (tester) async {
      await pumpEvening(tester, [(0, -5)], probability: 10);
      expect(find.text('비 올 확률'), findsOneWidget);
      expect(find.textContaining('미끄럼'), findsNothing);
    });
  });

  group('지금 날씨에 맞는 말', () {
    Future<void> pumpNow(
      WidgetTester tester, {
      required int code,
      double temp = 20,
      int hour = 12,
    }) async {
      final base = _weather();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Pretendard'),
          home: WeatherScreen(
            key: UniqueKey(),
            weather: WeatherResponse(
              currentTemp: temp,
              currentWeatherCode: code,
              currentPrecipitation: 0,
              hourly: base.hourly,
              daily: base.daily,
            ),
            now: DateTime(2026, 10, 14, hour),
          ),
        ),
      );
    }

    testWidgets('저녁 6시가 지나면 지난 저녁 기온 대신 지금 기온으로 말한다', (tester) async {
      await pumpNow(tester, code: 0, temp: 8, hour: 22);
      expect(find.text('지금은 8°, 겉옷 챙기세요!'), findsOneWidget);
      await pumpNow(tester, code: 0, temp: 24, hour: 18);
      expect(find.text('지금은 24°, 가볍게 입어도 돼요!'), findsOneWidget);
      await pumpNow(tester, code: 0, temp: 8, hour: 17);
      expect(find.text('저녁에도 19°, 가볍게 입어도 돼요!'), findsOneWidget);
    });

    testWidgets('거의 맑은 날은 대체로 맑음과 해 그림이다', (tester) async {
      await pumpNow(tester, code: 1);
      expect(find.text('포천 선단동 · 대체로 맑음'), findsOneWidget);
      expect(find.byIcon(Icons.wb_sunny_rounded), findsWidgets);
    });

    testWidgets('확률이 낮아도 지금 비나 눈이 오면 먼저 알린다', (tester) async {
      await pumpNow(tester, code: 61);
      expect(find.text('지금 비가 와요, 우산 챙기세요!'), findsOneWidget);
      await pumpNow(tester, code: 85);
      expect(find.text('지금 눈이 와요, 미끄럼 조심하세요!'), findsOneWidget);
    });
  });

  test('맑은 밤에는 해 대신 달을 그리고, 흐린 밤은 그대로다', () {
    expect(weatherIconFor(0), Icons.wb_sunny_rounded);
    expect(weatherIconFor(0, isDay: false), Icons.nightlight_round);
    expect(weatherIconFor(3, isDay: false), weatherIconFor(3));
  });
}
