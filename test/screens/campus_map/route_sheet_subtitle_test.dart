import 'package:daejin_app/screens/campus_map/campus_map_screen.dart';
import 'package:daejin_app/screens/campus_map/models/geo_point.dart';
import 'package:daejin_app/screens/campus_map/services/campus_route_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('출발·도착이 같은 건물이면 같은 건물이라고 알려 준다', () {
    const art = GeoPoint(lat: 37.8751114, lng: 127.1599429);
    expect(
      routeSheetSubtitle(
        route: CampusRoute(
          path: const [art],
          distanceMeters: 0,
          walkMinutes: 0,
        ),
        originLabel: '예술관',
        destinationLabel: '예술관',
        sameEndpoints: true,
      ),
      '출발지와 도착지가 같은 건물이에요',
    );
  });

  test('내 위치가 학교에서 멀면 걷는 시간 대신 떨어진 거리를 알려 준다', () {
    expect(
      routeSheetSubtitle(
        route: null,
        originLabel: '내 위치',
        destinationLabel: '체육관',
        sameEndpoints: false,
        farAwayMeters: 40400,
      ),
      '학교에서 약 40.4km 떨어져 있어요. 캠퍼스 안에서만 길을 안내해요',
    );
  });

  test('다른 건물이면 걷는 시간과 거리를 보여 준다', () {
    expect(
      routeSheetSubtitle(
        route: CampusRoute(
          path: const [
            GeoPoint(lat: 37.8751114, lng: 127.1599429),
            GeoPoint(lat: 37.8676956, lng: 127.156499),
          ],
          distanceMeters: 912.4,
          walkMinutes: 12,
        ),
        originLabel: '예술관',
        destinationLabel: '체육관',
        sameEndpoints: false,
      ),
      '걸어서 12분 · 912m',
    );
  });
}
