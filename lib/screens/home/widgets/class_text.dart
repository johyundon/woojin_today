import 'package:flutter/foundation.dart';

import '../../campus_map/models/campus_building.dart';
import '../../campus_map/models/geo_point.dart';
import '../../campus_map/services/campus_route_service.dart';

/// [room]이 "공다A 411"처럼 줄여 적혀 있어 건물 이름([building])을 함께 알려 줘야
/// 하는지. "인문학관 301"처럼 이름이 이미 있으면 false.
bool roomNeedsBuilding(String room, CampusBuilding? building) =>
    building != null &&
    room.isNotEmpty &&
    !room.replaceAll(' ', '').contains(building.name.replaceAll(' ', ''));

/// 캠퍼스 길 데이터는 한 번만 읽도록 앱 전체에서 같이 쓴다.
final _routeService = CampusRouteService();

/// 두 건물 사이의 걷는 길. 건물을 모르거나 같은 건물이면 null.
Future<CampusRoute?> campusRouteBetween(
  CampusBuilding? origin,
  CampusBuilding? destination,
) async {
  if (origin == null ||
      destination == null ||
      origin.name == destination.name) {
    return null;
  }
  try {
    return await _routeService.findRoute(
      origin: GeoPoint(lat: origin.lat, lng: origin.lng),
      destination: GeoPoint(lat: destination.lat, lng: destination.lng),
    );
  } catch (e) {
    debugPrint('[Home] 걷는 거리 계산 실패: $e');
    return null;
  }
}

/// "1시간 20분"처럼 걸리는 시간.
String durationLabel(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return [
    if (hours > 0) '$hours시간',
    if (hours == 0 || rest > 0) '$rest분',
  ].join(' ');
}

/// "오후 1시 30분"처럼 12시간으로 말하는 시각.
String clockLabel(int minutes) {
  final hour = minutes ~/ 60 > 12 ? minutes ~/ 60 - 12 : minutes ~/ 60;
  final half = minutes < 12 * 60 ? '오전' : '오후';
  return '$half $hour시${minutes % 60 == 0 ? '' : ' ${minutes % 60}분'}';
}

/// "인문학관 301"처럼 번호로 끝나면 "301호"라고 읽는다. "인102"처럼 건물을 한 글자로
/// 줄여 적었으면 "인문학관 102호"로, "공다A 411"처럼 줄여 적었으면 건물 이름을 뒤에
/// 붙여 준다. 강의실을 모르면 null.
String? placeLabel(String room, CampusBuilding? building) {
  if (room.isEmpty) return null;
  final place = RegExp(r'\d$').hasMatch(room) ? '$room호' : room;
  if (!roomNeedsBuilding(room, building)) return place;
  final short = RegExp(r'^[가-힣](\d+)$').firstMatch(room)?.group(1);
  return short == null
      ? '$place, ${building!.name}'
      : '${building!.name} $short호';
}
