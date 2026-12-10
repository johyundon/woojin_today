// 강의실 표(campus_rooms.dart)로 강의실 → 건물, 건물 → 강의실, 강의실 검색이
// 맞게 되는지 확인한다.

import 'package:flutter_test/flutter_test.dart';

import 'package:daejin_app/screens/campus_map/models/campus_building.dart';
import 'package:daejin_app/screens/campus_map/models/campus_rooms.dart';
import 'package:daejin_app/screens/campus_map/models/room_building.dart';

void main() {
  test('표의 모든 강의실 건물이 지도에 있다', () {
    final names = {for (final b in campusBuildings) b.name};
    for (final room in campusRooms) {
      expect(names, contains(room.building), reason: room.code);
    }
    expect(campusRooms.length, greaterThan(250));
  });

  test('번호는 띄어쓰기·대소문자·끝의 "호"를 무시하고 찾는다', () {
    expect(roomByCode('인102')?.name, '강의실');
    expect(roomByCode('공다A410')?.name, 'MacOS실습실');
    expect(roomByCode('공다 a 410호')?.name, 'MacOS실습실');
    expect(roomByCode('공다A107')?.building, '공대 다동');
    expect(roomByCode('인999'), isNull);
  });

  // 실제 시간표 강의실 칸은 "공다A 414 - VR실습실"처럼 번호 뒤에 이름이 붙어
  // 온다(docs/api 시간표 명세). 이름까지 맞춰 보느라 찾는 강의실 강조가 안
  // 됐다(2026-12-10 실기기).
  test('번호 뒤에 " - 이름"이 붙어 와도 강의실을 찾는다', () {
    expect(roomByCode('공다A 414 - VR실습실')?.code, '공다A 414');
    expect(roomByCode('공다B 412 - 마이크로컴퓨터실습실')?.code, '공다B 412');
    // 번호 안의 "-"(띄어쓰기 없음)는 번호 그대로 둔다.
    expect(roomByCode('인119-1 - 교양A/V강의실')?.code, '인119-1');
    expect(roomByCode('인119-1')?.code, '인119-1');
  });

  test('짧은 강의실 표기로 건물을 찾는다(표에 없는 번호도 앞부분으로)', () {
    expect(buildingForRoom('인102')?.name, '인문학관');
    expect(buildingForRoom('대교309')?.name, '대진교육관');
    expect(buildingForRoom('대101')?.name, '대학원');
    expect(buildingForRoom('음대101')?.name, '음악학관');
    expect(buildingForRoom('예B006')?.name, '예술관');
    expect(buildingForRoom('정보 403')?.name, '정보전산원');
    expect(buildingForRoom('인999')?.name, '인문학관');
    expect(buildingForRoom('공다A 407')?.name, '공대 다동');
  });

  test('건물의 강의실과 층', () {
    final rooms = roomsInBuilding('체육관');
    expect(rooms.map((r) => r.code), ['체213', '체216', '체219', '체237']);
    expect(rooms.first.floor, 2);
    expect(roomByCode('예B006')?.floor, 0);
    expect(roomsInBuilding('본관'), isEmpty);
  });

  test('번호가 맞는 강의실이 이름만 맞는 강의실보다 먼저, 최대 개수까지만', () {
    expect(roomsMatching('VR').map((r) => r.code), ['공다A 414']);
    expect(roomsMatching('공다a414').single.name, 'VR실습실');
    expect(roomsMatching('강의실').length, 30);
    expect(roomsMatching('  '), isEmpty);
  });
}
