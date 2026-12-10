import 'package:daejin_app/screens/campus_map/campus_map_screen.dart';
import 'package:daejin_app/screens/campus_map/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const gym = GeoPoint(lat: 37.8700, lng: 127.1550); // 체육관 자리(예시)
  const art = GeoPoint(lat: 37.8743, lng: 127.1599); // 예술관 자리(예시)

  // 체육관을 출발지로 고른 뒤 예술관을 도착지로 고르면, 경로 보기 전에도
  // 두 곳이 다 보여야 한다. 전에는 지도가 체육관에 머물렀다(2026-12-10).
  test('출발·도착을 다 골랐으면 두 곳을 함께 보여 준다', () {
    expect(endpointPreviewPoints(gym, art), [gym, art]);
  });

  test('한 곳만 골랐으면 그 한 곳만', () {
    expect(endpointPreviewPoints(null, art), [art]);
    expect(endpointPreviewPoints(gym, null), [gym]);
  });

  test('같은 자리는 한 번만', () {
    expect(endpointPreviewPoints(art, art), [art]);
  });

  test('아무것도 안 골랐으면 비어 있다', () {
    expect(endpointPreviewPoints(null, null), isEmpty);
  });
}
