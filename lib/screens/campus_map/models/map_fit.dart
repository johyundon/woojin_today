import 'dart:math' as math;

import 'geo_point.dart';

/// [points]가 화면에서 위·아래·왼쪽·오른쪽 여백을 뺀 빈 곳 안에 다 보이도록
/// 지도를 맞출 때 쓸 사각형의 두 꼭짓점(남서쪽·북동쪽)을 돌려준다.
///
/// 지도(kakao_map_sdk)는 "이 점들이 다 보이게"만 할 수 있고 여백은 사방에
/// 같은 값 하나만 받는다. 그래서 위 카드·아래 시트 높이만큼 사각형을 미리
/// 넓혀 두고, 이 사각형을 여백 0으로 맞추게 한다.
///
/// 계산: 길이 빈 곳에 꼭 맞을 때의 "화면 1픽셀당 각도" d를 구하고, 각
/// 여백(픽셀) × d만큼 사각형을 늘린다. 지도가 정수 확대 단계 때문에 그보다
/// 덜 확대돼도 사각형 가운데가 화면 가운데에 오므로 길은 빈 곳 안에 남는다.
/// 캠퍼스 넓이에서는 경도 1도의 길이를 가운데 위도의 cos 값으로 맞추면 충분하다.
({GeoPoint southWest, GeoPoint northEast}) fitBoxWithInsets(
  List<GeoPoint> points, {
  required double width,
  required double height,
  required double top,
  required double bottom,
  required double left,
  required double right,
}) {
  var minLat = points.first.lat, maxLat = minLat;
  var minLng = points.first.lng, maxLng = minLng;
  for (final p in points) {
    minLat = math.min(minLat, p.lat);
    maxLat = math.max(maxLat, p.lat);
    minLng = math.min(minLng, p.lng);
    maxLng = math.max(maxLng, p.lng);
  }
  final cosLat = math.cos((minLat + maxLat) / 2 * math.pi / 180);
  final freeWidth = math.max(width - left - right, 1.0);
  final freeHeight = math.max(height - top - bottom, 1.0);
  final fitted = math.max(
    (maxLng - minLng) * cosLat / freeWidth,
    (maxLat - minLat) / freeHeight,
  );
  // 점이 하나뿐이면 폭이 0이라, 1픽셀에 약 1m(위도 0.00001도)로 잡는다.
  final degPerPx = fitted > 0 ? fitted : 0.00001;
  return (
    southWest: GeoPoint(
      lat: minLat - bottom * degPerPx,
      lng: minLng - left * degPerPx / cosLat,
    ),
    northEast: GeoPoint(
      lat: maxLat + top * degPerPx,
      lng: maxLng + right * degPerPx / cosLat,
    ),
  );
}
