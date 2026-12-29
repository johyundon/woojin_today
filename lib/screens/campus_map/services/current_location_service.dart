import 'package:geolocator/geolocator.dart';

import '../models/geo_point.dart';

/// 현재 위치를 알 수 없는 이유.
enum LocationProblem {
  /// 휴대폰의 위치 서비스(GPS)가 꺼져 있다.
  serviceOff,

  /// 이 앱의 위치 권한이 없다.
  noPermission,

  /// 권한은 있지만 제때 위치를 찾지 못했다(건물 안 등).
  notFound,
}

/// [problem]을 알리는 배너의 제목과 설명. 권한이 켜져 있는데도 "권한을 켜
/// 주세요"라고 하지 않게 이유마다 다르게 알려 준다.
(String, String) locationProblemText(LocationProblem problem) =>
    switch (problem) {
      LocationProblem.serviceOff => ('휴대폰의 위치가 꺼져 있어요', '휴대폰 설정에서 위치를 켜 주세요.'),
      LocationProblem.noPermission => (
        '위치 권한이 없어요',
        '휴대폰 설정에서 이 앱의 위치 권한을 허용해 주세요.',
      ),
      LocationProblem.notFound => (
        '현재 위치를 찾지 못했어요',
        '창가나 건물 밖에서 잠시 후 다시 눌러 주세요.',
      ),
    };

typedef CurrentLocation = ({GeoPoint? point, LocationProblem? problem});

/// 기기의 현재 위치를 한 번 읽어 온다.
///
/// 위치 권한은 처음 부를 때만 묻는다. 거부했거나 위치 서비스가 꺼져 있거나
/// 읽다가 실패하면 위치 대신 이유([LocationProblem])를 돌려준다(지도는 초록 점
/// 없이 그대로 쓴다).
class CurrentLocationService {
  const CurrentLocationService();

  Future<CurrentLocation> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return (point: null, problem: LocationProblem.serviceOff);
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return (point: null, problem: LocationProblem.noPermission);
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 6),
        ),
      );
      return (
        point: GeoPoint(lat: position.latitude, lng: position.longitude),
        problem: null,
      );
    } catch (_) {
      // 새 위치를 제때 못 받으면 기기가 마지막으로 알던 위치라도 쓴다.
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          return (
            point: GeoPoint(lat: last.latitude, lng: last.longitude),
            problem: null,
          );
        }
      } catch (_) {
        // 아래에서 못 찾은 것으로 알린다.
      }
      return (point: null, problem: LocationProblem.notFound);
    }
  }
}
