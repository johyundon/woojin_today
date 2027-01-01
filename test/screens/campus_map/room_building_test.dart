// 시간표 강의실 글자에서 캠퍼스 건물을 찾는 규칙과, 시간대별 강의실 고르기를 검증한다.

import 'package:flutter_test/flutter_test.dart';

import 'package:daejin_app/screens/campus_map/models/room_building.dart';
import 'package:daejin_app/services/class_schedule_parser.dart';
import 'package:daejin_app/services/course_catalog_service.dart';

void main() {
  group('buildingForRoom', () {
    test('건물 목록 이름 + 호수면 그 건물을 찾는다(공백 유무 무관)', () {
      expect(buildingForRoom('인문학관 302')?.name, '인문학관');
      expect(buildingForRoom('사회과학관202')?.name, '사회과학관');
      expect(buildingForRoom('공대가동 101')?.name, '공대 가동');
    });

    test('줄임말은 별칭 표로 바꿔 찾는다', () {
      expect(buildingForRoom('인문관302호')?.name, '인문학관');
      expect(buildingForRoom('사회관 105')?.name, '사회과학관');
    });

    test('시간표의 "공다A 4…" 같은 공대 줄임말도 찾는다', () {
      expect(buildingForRoom('공다A 407')?.name, '공대 다동');
      expect(buildingForRoom('공다B408')?.name, '공대 다동');
      expect(buildingForRoom('공가A 101')?.name, '공대 가동');
      expect(buildingForRoom('공나 201')?.name, '공대 나동');
    });

    test('모르는 건물이거나 비어 있으면 null', () {
      expect(buildingForRoom('공학관201'), isNull);
      expect(buildingForRoom(''), isNull);
      expect(buildingForRoom('302'), isNull);
    });
  });

  group('roomForSlot', () {
    TodayClass classAt(String raw, String room, int index) {
      final course = CourseCatalogItem(
        seq: 1,
        courseCode: 'X',
        section: '01',
        courseName: '과목',
        courseType: '전선',
        credit: 3,
        targetGrade: '',
        professor: '',
        rawSchedule: raw,
        room: room,
        isClosed: false,
        capacity: 0,
        waitlistCount: 0,
        enrollmentRatio: '',
      );
      return (course: course, slot: parseRawSchedule(raw)[index]);
    }

    test('강의실이 하나면 그대로', () {
      expect(roomForSlot(classAt('월09:00-10:15', '인문학관301', 0)), '인문학관301');
    });

    test('/로 나뉘면 같은 순서의 시간대 강의실을 고른다', () {
      const raw = '월09:00-10:15,수09:00-10:15';
      const room = '인문학관301/사회과학관202';
      expect(roomForSlot(classAt(raw, room, 0)), '인문학관301');
      expect(roomForSlot(classAt(raw, room, 1)), '사회과학관202');
    });
  });

  test('강의실마다 나누고, 방 이름 안의 /일 수 있으면 나누지 않는다', () {
    expect(splitRooms('공다A 414 - VR실습실 / 인102'), ['공다A 414 - VR실습실', '인102']);
    expect(splitRooms('온라인/인102'), ['온라인', '인102']);
    expect(splitRooms('공다A 411 - 강의/실습실'), ['공다A 411 - 강의/실습실']);
    expect(splitRooms(''), isEmpty);
  });

  test('찾아가는 데 필요한 번호만 남기고 방 이름은 뺀다', () {
    expect(shortRoom('공다A 411 - 강의실(공용)'), '공다A 411');
    expect(shortRoom('공다A 414 - VR실습실/공다B 412 - 실습실'), '공다A 414, 공다B 412');
    // 번호 안의 "-"는 그대로 둔다.
    expect(shortRoom('인119-1 - 일반강의실'), '인119-1');
    expect(shortRoom('인문학관 301'), '인문학관 301');
    expect(shortRoom(''), '');
  });
}
