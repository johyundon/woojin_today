import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/air_quality_service.dart';
import '../../services/weather_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/pressable.dart';
import 'weather_screen.dart';

/// 날씨를 직접 조회한 뒤 [WeatherScreen]을 보여주는 진입 화면. 모아보기처럼
/// 날씨 데이터를 들고 있지 않은 곳에서 연다. 조회 중에는 스피너, 실패하면
/// 안내 문구와 "다시 시도" 버튼을 보여준다.
class WeatherPage extends StatefulWidget {
  const WeatherPage({
    this.service,
    this.airQualityService,
    this.now,
    super.key,
  });

  /// 테스트에서 mock을 주입하기 위한 옵션. 기본값은 실제 서비스.
  final WeatherService? service;
  final AirQualityService? airQualityService;
  final DateTime Function()? now;

  /// 앱으로 돌아왔을 때, 받은 지 이만큼 지났으면 날씨를 새로 받는다.
  static const refreshAfter = Duration(minutes: 10);

  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> with WidgetsBindingObserver {
  late final WeatherService _service = widget.service ?? WeatherService();
  late final AirQualityService _airService =
      widget.airQualityService ?? AirQualityService();
  WeatherResponse? _weather;
  AirQuality? _airQuality;
  bool _hasError = false;

  /// 지금 보여 주는 날씨를 받은 시각.
  DateTime? _loadedAt;

  DateTime _now() => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 켜 둔 채 나갔다 돌아오면 아까 날씨가 "지금"으로 남지 않게 새로 받는다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final loadedAt = _loadedAt;
    if (state != AppLifecycleState.resumed || loadedAt == null) return;
    final now = _now();
    if (now.difference(loadedAt) < WeatherPage.refreshAfter) return;
    // 어제 받은 날씨는 "오늘"로 보이므로, 새로 받을 때까지 치운다.
    if (!DateUtils.isSameDay(loadedAt, now)) _weather = null;
    _load();
  }

  Future<void> _load() async {
    setState(() => _hasError = false);
    try {
      // 미세먼지는 덤이라 실패해도 날씨 화면은 띄운다(카드에 "-" 표시).
      final airFuture = _airService.fetchAirQuality().then<AirQuality?>(
        (air) => air,
        onError: (Object e) {
          debugPrint('[Weather] 미세먼지 조회 실패: $e');
          return null;
        },
      );
      final weather = await _service.fetchWeather();
      final air = await airFuture;
      if (!mounted) return;
      setState(() {
        _weather = weather;
        _airQuality = air;
        _loadedAt = _now();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _hasError = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final weather = _weather;
    if (weather != null) {
      return WeatherScreen(
        weather: weather,
        airQuality: _airQuality,
        now: widget.now?.call(),
      );
    }

    // 밝은 바탕이라 상태 표시줄 글자를 어둡게 한다.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: SafeArea(
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 0, 0),
                child: Pressable.icon(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: AppColors.textStrong,
                      size: 15,
                      semanticLabel: '뒤로',
                    ),
                  ),
                ),
              ),
              Center(
                child: _hasError
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            '날씨를 불러오지 못했어요',
                            style: TextStyle(
                              color: AppColors.textStrong,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Pressable.effect(
                            child: ElevatedButton(
                              onPressed: _load,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.blue,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                '다시 시도',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      )
                    : const CircularProgressIndicator(color: AppColors.blue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
