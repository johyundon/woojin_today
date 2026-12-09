// 검색·시간표에서 건물을 정해 지도를 열면 캠퍼스 전체가 아니라 건물이
// 크게 보이게 확대해서 여는지 확인한다(동료 피드백 2026-12-09).

import 'package:daejin_app/screens/campus_map/campus_map_screen.dart';
import 'package:daejin_app/screens/campus_map/models/campus_building.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('건물을 정해 열면 건물 확대(17), 아니면 캠퍼스 전체(16)', () {
    expect(campusMapInitialZoom(campusBuildings.first), 17);
    expect(campusMapInitialZoom(null), 16);
    expect(campusBuildingZoomLevel, 17);
  });
}
