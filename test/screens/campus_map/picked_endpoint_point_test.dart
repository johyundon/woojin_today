import 'package:daejin_app/screens/campus_map/campus_map_screen.dart';
import 'package:daejin_app/screens/campus_map/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const gym = GeoPoint(lat: 37.8700, lng: 127.1550); // 체육관 자리(예시)
  const art = GeoPoint(lat: 37.8743, lng: 127.1599); // 예술관 자리(예시)

  // 체육관을 출발지로 고른 뒤 예술관을 도착지로 고르면, 첫 번째처럼 예술관으로
  // 가까이 가야 한다. 전에는 두 곳을 다 담으려고 지도가 멀어져 예술관이 작게
  // 보였다(2026-12-10 사용자 확인). 두 곳은 "경로 보기"에서 길과 함께 본다.
  test('도착지를 고르면 출발지가 있어도 도착지로 간다', () {
    expect(pickedEndpointPoint(gym, art, pickedOrigin: false), art);
  });

  test('출발지를 고르면 도착지가 있어도 출발지로 간다', () {
    expect(pickedEndpointPoint(gym, art, pickedOrigin: true), gym);
  });

  test('고른 칸 자리를 모르면(내 위치를 아직 못 찾음) 다른 칸으로 간다', () {
    expect(pickedEndpointPoint(null, art, pickedOrigin: true), art);
    expect(pickedEndpointPoint(gym, null, pickedOrigin: false), gym);
  });

  test('아무것도 모르면 옮기지 않는다', () {
    expect(pickedEndpointPoint(null, null, pickedOrigin: true), isNull);
  });
}
