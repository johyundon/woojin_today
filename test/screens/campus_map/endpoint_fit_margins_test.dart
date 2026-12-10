import 'package:daejin_app/screens/campus_map/campus_map_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// 출발지를 고른 뒤 도착지를 고르면 두 곳이 다 보이게 지도를 맞추는데,
// 위쪽 여백이 출발·도착 카드 아래 40뿐이라 도착 핀이 "현재 위치" 버튼
// (카드 아래 16, 높이 약 48)과 길 자료 표시에 가려 지도가 안 옮겨 간 것처럼
// 보였다(2026-12-10 안드로이드 에뮬레이터).
void main() {
  // 안드로이드 에뮬레이터(Pixel 7)에서 잰 값: 출발·도착 카드 아래 끝 200.
  const header = 200.0;
  const safe = EdgeInsets.only(top: 24);

  test('위쪽 여백은 현재 위치 버튼과 핀 높이까지 비운다', () {
    final m = endpointFitMargins(headerHeight: header, safe: safe);
    // 버튼 아래 끝(200 + 16 + 48)보다 핀 높이(약 40)만큼 더 내려와야 한다.
    expect(m.top, greaterThanOrEqualTo(header + 16 + 48 + 40));
  });

  test('헤더 실측이 아직 작아도 출발·도착 카드 높이만큼은 비운다', () {
    final m = endpointFitMargins(headerHeight: 120, safe: safe);
    expect(m.top, greaterThanOrEqualTo(24 + 160 + 16 + 48 + 40));
  });

  test('양옆은 핀이 화면 끝에 붙지 않게 넉넉히 비운다', () {
    final m = endpointFitMargins(headerHeight: header, safe: safe);
    expect(m.left, greaterThanOrEqualTo(64));
    expect(m.right, greaterThanOrEqualTo(64));
  });
}
