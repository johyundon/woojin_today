import 'package:daejin_app/screens/campus_map/models/geo_point.dart';
import 'package:daejin_app/screens/campus_map/models/map_fit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 대진대 안 남북으로 긴 길(위도 0.004도 ≈ 440m, 경도 0.001도).
  const route = [
    GeoPoint(lat: 37.870, lng: 127.157),
    GeoPoint(lat: 37.874, lng: 127.158),
  ];

  test('여백이 사방 같으면 사각형 가운데가 길 가운데와 같다', () {
    final box = fitBoxWithInsets(
      route,
      width: 440,
      height: 956,
      top: 48,
      bottom: 48,
      left: 48,
      right: 48,
    );
    expect((box.southWest.lat + box.northEast.lat) / 2, closeTo(37.872, 1e-9));
    expect(
      (box.southWest.lng + box.northEast.lng) / 2,
      closeTo(127.1575, 1e-9),
    );
  });

  test('위 여백이 크면 사각형이 북쪽으로 더 늘어나 길이 화면 아래쪽 빈 곳에 온다', () {
    final box = fitBoxWithInsets(
      route,
      width: 440,
      height: 956,
      top: 300,
      bottom: 100,
      left: 48,
      right: 48,
    );
    final north = box.northEast.lat - 37.874;
    final south = 37.870 - box.southWest.lat;
    expect(north / south, closeTo(3, 1e-9));
  });

  test('세로로 꽉 차는 길은 사각형 높이가 화면 높이와 비율이 맞다', () {
    final box = fitBoxWithInsets(
      route,
      width: 440,
      height: 956,
      top: 300,
      bottom: 100,
      left: 48,
      right: 48,
    );
    // 길 0.004도가 빈 곳 556픽셀에 맞으니, 사각형은 956픽셀만큼이다.
    expect(
      box.northEast.lat - box.southWest.lat,
      closeTo(0.004 * 956 / 556, 1e-9),
    );
  });

  test('점이 하나여도 크기가 있는 사각형을 만든다', () {
    final box = fitBoxWithInsets(
      const [GeoPoint(lat: 37.87, lng: 127.157)],
      width: 440,
      height: 956,
      top: 100,
      bottom: 100,
      left: 48,
      right: 48,
    );
    expect(box.northEast.lat, greaterThan(box.southWest.lat));
    expect(box.northEast.lng, greaterThan(box.southWest.lng));
  });
}
