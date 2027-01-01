import 'package:flutter/material.dart';

import '../../services/air_quality_service.dart';
import '../../services/weather_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/ui_colors.dart';
import '../../utils/weekday_labels.dart';
import '../../widgets/data_credit.dart';

import '../../widgets/app_card.dart';
import '../home/widgets/weather_indicator.dart' show weatherDisplay;

/// 지금부터 몇 시간 뒤의 예보를 시간대 줄에 보여줄지("지금" 다음 5칸).
const _hourOffsets = [1, 2, 3, 5, 8];

/// 비 올 확률이 이 값(%) 이상이면 "비 올 것 같은 날"로 보고 카드 숫자를 회색으로
/// 둔다(아래 조언 문구가 우산을 권하는 기준과 같다).
const _rainyProbability = 50;

/// v7 디자인 49·50 weather에서 옮긴 이 화면 전용 색.
const _darkText = UiColors.ink;
const _hourLabel = UiColors.sub;
const _nowLabel = Colors.white;
const _rainIcon = Color(0xFF1C7ED6); // 비·뇌우 아이콘
const _cloudIcon = Color(0xFF7A818C); // 흐림 아이콘
const _partlyIcon = Color(0xFF8CA0B3); // 구름 조금 아이콘
const _sunIcon = Color(0xFFF2A81D); // 맑음 아이콘 rgb(242, 168, 29)

/// 시간대 줄 아이콘과 색. Flutter 기본 아이콘에는 디자인의 partly_cloudy_day·
/// rainy가 없어 wb_cloudy·umbrella로 대신한다.
({IconData icon, Color color}) _hourIconStyle(int code, {required bool isDay}) {
  if (code == 0 || code == 1) {
    return (icon: weatherIconFor(code, isDay: isDay), color: _sunIcon);
  }
  if (code == 2) {
    return (icon: Icons.wb_cloudy_rounded, color: _partlyIcon);
  }
  if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) {
    return (icon: Icons.umbrella_rounded, color: _rainIcon);
  }
  if (code >= 95 && code <= 99) {
    return (icon: Icons.thunderstorm_rounded, color: _rainIcon);
  }
  return (icon: weatherIconFor(code), color: _cloudIcon);
}

/// 눈 예보 코드인지(71~77 눈, 85·86 소낙눈).
bool _isSnow(int code) =>
    (code >= 71 && code <= 77) || code == 85 || code == 86;

/// 비 예보 코드인지(이슬비·비·소나기·뇌우).
bool _isRain(int code) => code >= 51 && !_isSnow(code);

/// 날씨 코드에 맞는 아이콘(기존 [weatherDisplay] 구분을 둥근 아이콘으로). 맑은
/// 밤에는 해 대신 달을 쓴다.
IconData weatherIconFor(int code, {bool isDay = true}) {
  if (code == 0 || code == 1) {
    return isDay ? Icons.wb_sunny_rounded : Icons.nightlight_round;
  }
  if (code == 45 || code == 48) return Icons.foggy;
  if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) {
    return Icons.umbrella_rounded;
  }
  if (_isSnow(code)) return Icons.ac_unit_rounded;
  if (code >= 95 && code <= 99) return Icons.thunderstorm_rounded;
  return Icons.cloud_rounded;
}

/// 흰 바탕에 놓는 날씨 아이콘의 색. 맑으면(해와 달) 노랑, 비와 눈은 파랑, 흐리면 회색.
Color weatherColorFor(int code) {
  final icon = weatherIconFor(code);
  if (icon == Icons.wb_sunny_rounded) return UiColors.yellow.color;
  if (icon == Icons.cloud_rounded || icon == Icons.foggy) {
    return UiColors.navOff;
  }
  return UiColors.blue;
}

/// "오늘 학교 날씨" 화면. 캠퍼스 좌표 고정 날씨([WeatherResponse])를
/// 한눈에 보여준다. [now]는 "지금"을 정하는 기준으로, 테스트에서 고정하기 위해
/// 주입할 수 있다.
class WeatherScreen extends StatelessWidget {
  const WeatherScreen({
    required this.weather,
    this.airQuality,
    this.now,
    super.key,
  });

  final WeatherResponse weather;

  /// 미세먼지. 조회에 실패했거나 아직 없으면 null이고, 카드에는 "-"가 뜬다.
  final AirQuality? airQuality;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final current = now ?? DateTime.now();
    final today = weather.daily.first;
    final slots = _hourSlots(current);
    final rainProbability = _rainProbability(current);
    final rainName = _rainName(current);
    final airGrade = airQuality?.grade;
    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppPageBar(title: '오늘 학교 날씨'),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  _CurrentCard(
                    style: _hourIconStyle(
                      weather.currentWeatherCode,
                      isDay: weather.isDay,
                    ),
                    conditionLabel: _conditionLabel(weather.currentWeatherCode),
                    temp: weather.currentTemp,
                    tempMax: today.tempMax,
                    tempMin: today.tempMin,
                    apparentTemp: weather.currentApparentTemp,
                  ),
                  const SizedBox(height: 12),
                  _AdviceChip(message: _advice(current)),
                  const SizedBox(height: 11),
                  _HourlyStrip(
                    nowTemp: weather.currentTemp,
                    nowIcon: weatherIconFor(
                      weather.currentWeatherCode,
                      isDay: weather.isDay,
                    ),
                    slots: slots,
                  ),
                  const SizedBox(height: 13),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _InfoCard(
                            icon: rainName == '눈'
                                ? Icons.ac_unit_rounded
                                : Icons.umbrella_rounded,
                            label: '$rainName 올 확률',
                            value: _percent(rainProbability),
                            // 비 걱정이 없으면 파랑, 높으면(50% 이상) 회색.
                            good:
                                rainProbability != null &&
                                rainProbability < _rainyProbability,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _InfoCard(
                            icon: Icons.air_rounded,
                            label: '미세먼지',
                            value: airGrade?.label ?? '-',
                            // 좋음·보통이면 파랑, 나쁨 이상이거나 값이 없으면 회색.
                            good:
                                airGrade == AirGrade.good ||
                                airGrade == AirGrade.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 13),
                  _WeeklyCard(days: weather.daily, todayRain: rainProbability),
                  const SizedBox(height: 14),
                  const DataCredit(
                    links: [
                      ('날씨·대기질 자료: Open-Meteo.com', 'https://open-meteo.com/'),
                      (
                        'CC BY 4.0',
                        'https://creativecommons.org/licenses/by/4.0/',
                      ),
                    ],
                    note: '앱에 맞게 바꿔 표시했어요',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// [now] 기준 [_hourOffsets] 시간 뒤의 (시각 라벨, 아이콘, 기온) 목록. 해당
  /// 시각 데이터가 응답에 없으면 그 칸은 건너뛴다.
  List<_HourSlot> _hourSlots(DateTime now) {
    final byTime = {for (final h in weather.hourly) h.time: h};
    final base = DateTime(now.year, now.month, now.day, now.hour);
    final slots = <_HourSlot>[];
    for (final offset in _hourOffsets) {
      final t = base.add(Duration(hours: offset));
      final key =
          '${t.year}-${_two(t.month)}-${_two(t.day)}T${_two(t.hour)}:00';
      final hour = byTime[key];
      if (hour == null) continue;
      slots.add(
        _HourSlot(
          label: '${t.hour}시',
          style: _hourIconStyle(hour.weatherCode, isDay: hour.isDay),
          temp: hour.temperature,
        ),
      );
    }
    return slots;
  }

  /// 지금 시각부터 오늘 밤 23시까지 중 가장 높은 비 올 확률. 이미 지나간
  /// 새벽 비 예보가 하루 종일 남아 보이지 않게 하려는 것이다. 시간별 값이
  /// 하나도 없으면 하루 최대값을 그대로 쓰고, 그것도 없으면 null이다.
  int? _rainProbability(DateTime now) {
    int? highest;
    for (final h in _restOfToday(now)) {
      if (highest == null || h.precipitationProbability > highest) {
        highest = h.precipitationProbability;
      }
    }
    return highest ?? weather.daily.first.precipitationProbabilityMax;
  }

  /// 지금 시각부터 오늘 밤 23시까지의 시간별 예보.
  Iterable<HourlyWeather> _restOfToday(DateTime now) {
    final date = weather.daily.first.date;
    final nowKey =
        '${now.year}-${_two(now.month)}-${_two(now.day)}T${_two(now.hour)}:00';
    return weather.hourly.where(
      (h) => h.time.startsWith(date) && h.time.compareTo(nowKey) >= 0,
    );
  }

  /// 오늘 남은 시간에 올 것: "비", "눈", "비·눈". 예보 그림이 맑음·흐림이어도
  /// 확률이 높은 시각이 있어, 그때는 영하면 눈, 아니면 비로 본다. 아무 소식이
  /// 없으면 "비"다.
  String _rainName(DateTime now) {
    var rain = false;
    var snow = false;
    for (final h in _restOfToday(now)) {
      final code = h.weatherCode;
      if (_isSnow(code)) {
        snow = true;
      } else if (_isRain(code)) {
        rain = true;
      } else if (h.precipitationProbability >= _rainyProbability) {
        h.temperature < 0 ? snow = true : rain = true;
      }
    }
    if (!snow) return '비';
    return rain ? '비·눈' : '눈';
  }

  /// 흰 카드 한 줄 조언. 지금 오는 비·눈, 비·눈 소식 순으로 먼저 알리고,
  /// 그다음 저녁(18시) 기온이 쌀쌀하면 겉옷을 권한다. 저녁이 되면 지금 기온으로 말한다.
  String _advice(DateTime now) {
    final today = weather.daily.first;
    if (_isSnow(weather.currentWeatherCode)) {
      return '지금 눈이 와요, 미끄럼 조심하세요!';
    }
    if (_isRain(weather.currentWeatherCode)) {
      return '지금 비가 와요, 우산 챙기세요!';
    }
    final rainProbability = _rainProbability(now);
    if (rainProbability != null && rainProbability >= _rainyProbability) {
      final name = _rainName(now);
      final tip = name == '눈' ? '미끄럼 조심하세요!' : '우산 챙기세요!';
      return '$name 올 확률 $rainProbability%, $tip';
    }
    if (now.hour >= 18) {
      final temp = weather.currentTemp.round();
      return weather.currentTemp <= 15
          ? '지금은 $temp°, 겉옷 챙기세요!'
          : '지금은 $temp°, 가볍게 입어도 돼요!';
    }
    final date = today.date;
    for (final h in weather.hourly) {
      if (h.time == '${date}T18:00') {
        return h.temperature <= 15
            ? '저녁엔 ${h.temperature.round()}°, 겉옷 챙기세요!'
            : '저녁에도 ${h.temperature.round()}°, 가볍게 입어도 돼요!';
      }
    }
    return '오늘은 ${weather.currentTemp.round()}°, 편하게 다녀오세요!';
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// 큰 카드에 쓰는 상태 문구. 1은 거의 맑은 날이고, 2~3은 "구름 많음"으로 묶는다.
  static String _conditionLabel(int code) => switch (code) {
    1 => '대체로 맑음',
    2 || 3 => '구름 많음',
    _ => weatherDisplay(code).label,
  };
}

String _degrees(double? value) => value == null ? '-' : '${value.round()}°';

String _percent(int? value) => value == null ? '-' : '$value%';

class _HourSlot {
  const _HourSlot({
    required this.label,
    required this.style,
    required this.temp,
  });

  final String label;
  final ({IconData icon, Color color}) style;
  final double temp;
}

/// 숫자 뒤에 0.75배 크기의 "°"를 위쪽에 맞춰 붙인다(디자인: 74px 숫자에 55.5px
/// 기호를 5px 아래, 14px 숫자에 10.5px 기호를 1px 아래).
Widget _degreeText(int value, TextStyle style) {
  final size = style.fontSize!;
  return Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$value', style: style),
      Padding(
        padding: EdgeInsets.only(top: size * 0.07),
        child: Text('°', style: style.copyWith(fontSize: size * 0.75)),
      ),
    ],
  );
}

class _CurrentCard extends StatelessWidget {
  const _CurrentCard({
    required this.style,
    required this.conditionLabel,
    required this.temp,
    required this.tempMax,
    required this.tempMin,
    required this.apparentTemp,
  });

  final ({IconData icon, Color color}) style;
  final String conditionLabel;
  final double temp;
  final double? tempMax;
  final double? tempMin;
  final double? apparentTemp;

  @override
  Widget build(BuildContext context) {
    final detail = [
      '최고 ${_degrees(tempMax)}',
      '최저 ${_degrees(tempMin)}',
      if (apparentTemp != null) '체감 ${apparentTemp!.round()}°',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 오른쪽의 날씨 그림(글자가 길면 그 뒤에 깔린다).
          Positioned(
            right: 8,
            top: 18,
            child: Icon(style.icon, size: 88, color: style.color),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '포천 선단동 · $conditionLabel',
                style: const TextStyle(
                  color: UiColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
              _degreeText(
                temp.round(),
                const TextStyle(
                  color: UiColors.ink,
                  fontSize: 96,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  letterSpacing: -5,
                ),
              ),
              Text(
                detail,
                style: const TextStyle(
                  color: UiColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AdviceChip extends StatelessWidget {
  const _AdviceChip({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Text(
        message,
        style: const TextStyle(
          color: UiColors.ink,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          height: 1.4,
        ),
      ),
    );
  }
}

/// 오늘부터 일주일 날씨. 한 줄에 하루씩 요일·그림·비나 눈 올 확률·최저/최고 기온.
class _WeeklyCard extends StatelessWidget {
  const _WeeklyCard({required this.days, required this.todayRain});

  final List<DailyWeather> days;

  /// 오늘 줄의 확률. 위쪽 확률 칸과 같게 지나간 시간을 뺀 값이다.
  final int? todayRain;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      decoration: appCardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '일주일 날씨',
            style: TextStyle(
              color: AppColors.textSub,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          for (final (i, day) in days.indexed) _dayRow(i, day),
        ],
      ),
    );
  }

  Widget _dayRow(int index, DailyWeather day) {
    TextStyle style(Color color, FontWeight weight) =>
        TextStyle(color: color, fontSize: 14, fontWeight: weight, height: 1.4);
    final weekday = weekdayLabelsMonFirst[DateTime.parse(day.date).weekday - 1];
    final code = day.weatherCode;
    final icon = code == null ? null : _hourIconStyle(code, isDay: true);
    final rain = index == 0 ? todayRain : day.precipitationProbabilityMax;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(switch (index) {
              0 => '오늘',
              1 => '내일',
              _ => '$weekday요일',
            }, style: style(_darkText, FontWeight.w700)),
          ),
          Icon(icon?.icon, size: 19, color: icon?.color),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                _percent(rain),
                style: style(
                  rain != null && rain >= _rainyProbability
                      ? AppColors.blue
                      : AppColors.textSub,
                  FontWeight.w600,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Text.rich(
              TextSpan(
                text: _degrees(day.tempMin),
                style: style(AppColors.textSub, FontWeight.w600),
                children: [
                  const TextSpan(text: '  /  '),
                  TextSpan(
                    text: _degrees(day.tempMax),
                    style: style(_darkText, FontWeight.w700),
                  ),
                ],
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _HourlyStrip extends StatelessWidget {
  const _HourlyStrip({
    required this.nowTemp,
    required this.nowIcon,
    required this.slots,
  });

  final double nowTemp;
  final IconData nowIcon;
  final List<_HourSlot> slots;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: appCardBox(),
      child: Row(
        children: [
          Expanded(
            child: _HourCell(
              label: '지금',
              icon: nowIcon,
              iconColor: Colors.white,
              temp: nowTemp,
              highlighted: true,
            ),
          ),
          for (final slot in slots) ...[
            const SizedBox(width: 4),
            Expanded(
              child: _HourCell(
                label: slot.label,
                icon: slot.style.icon,
                iconColor: slot.style.color,
                temp: slot.temp,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HourCell extends StatelessWidget {
  const _HourCell({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.temp,
    this.highlighted = false,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final double temp;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.blue : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: highlighted ? _nowLabel : _hourLabel,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          Icon(icon, size: 19, color: iconColor),
          const SizedBox(height: 6),
          _degreeText(
            temp.round(),
            TextStyle(
              color: highlighted ? Colors.white : _darkText,
              fontSize: 14,
              fontWeight: highlighted ? FontWeight.w600 : FontWeight.w700,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.good,
  });

  final IconData icon;
  final String label;
  final String value;

  /// 좋은 상태(비 걱정 없음·공기 좋음)면 값을 파랑, 아니면 회색으로 쓴다.
  final bool good;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: appCardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: AppColors.textSub),
              const SizedBox(width: 5),
              // "비·눈 올 확률"은 좁은 폰의 큰 글씨에서 칸에 꽉 찬다.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.textSub,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: good ? AppColors.blueText : AppColors.textBody,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              height: 1.4,
              letterSpacing: -0.99,
            ),
          ),
        ],
      ),
    );
  }
}
