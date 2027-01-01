import '../../../services/class_schedule_parser.dart';
import '../../../utils/time_format.dart';
import '../../../utils/weekday_labels.dart';
import 'campus_building.dart';
import 'campus_rooms.dart';

/// 시간표 강의실 글자 앞부분(공백 뺀 건물 이름) → [campusBuildings]의 건물 이름.
/// 건물 목록 이름과 그대로 같은 경우는 따로 적지 않아도 된다.
///
/// *** 미검증 *** 실제 시간표 응답의 강의실 표기를 아직 다 확인하지 못해,
/// 흔히 쓰는 줄임말만 넣었다. 못 찾으면 null이 되어 걷는 거리를 숨긴다.
const Map<String, String> _roomPrefixAliases = {
  '인문관': '인문학관',
  '인문': '인문학관',
  '사회관': '사회과학관',
  '사과관': '사회과학관',
  '교육관': '대진교육관',
  '공대가동': '공대 가동',
  '공대나동': '공대 나동',
  '공대다동': '공대 다동',
  '공학관가동': '공대 가동',
  '공학관나동': '공대 나동',
  '공학관다동': '공대 다동',
  // 시간표 표에 "공다A 4…", "공다B 4…"처럼 줄여 나온다(A·B는 같은 건물의
  // 날개로 보고 한 건물로 친다). *** 미검증 *** 전체 강의실 글자는 아직 못 봄.
  '공가': '공대 가동',
  '공가A': '공대 가동',
  '공가B': '공대 가동',
  '공나': '공대 나동',
  '공나A': '공대 나동',
  '공나B': '공대 나동',
  '공다': '공대 다동',
  '공다A': '공대 다동',
  '공다B': '공대 다동',
  '가동': '공대 가동',
  '나동': '공대 나동',
  '다동': '공대 다동',
  '도서관': '중앙도서관',
  '미술관': '미술학관',
  '음악관': '음악학관',
  '생과관': '생활과학관',
  '생활관': '생활과학관',
  '실습관': '산학협동실습관',
  // 학교 강의실 표의 짧은 표기("인102", "대교103", "산학 102" 등).
  // 표([campusRooms])에 없는 번호도 건물은 찾을 수 있게 앞부분만 적는다.
  '인': '인문학관',
  '사': '사회과학관',
  '대교': '대진교육관',
  '대': '대학원',
  '국': '국제학관',
  '예': '예술관',
  '예B': '예술관',
  '음': '음악학관',
  '음대': '음악학관',
  '체': '체육관',
  '산학': '산학협동실습관',
  '정보': '정보전산원',
};

/// 같은 과목이 시간대마다 강의실이 다르면 `강의실1/강의실2`처럼 `/`로 나뉘어
/// 오고, 순서는 강의시간 순서와 같다(학교 그림 시간표의 요일별 강의실과 대조함,
/// docs/api의 내 시간표). [item]의 시간대에 해당하는 강의실을 돌려준다.
/// 짝을 확실히 알 수 없으면 원문 그대로 돌려준다.
String roomForSlot(TodayClass item) => roomAtTime(
  item.course.room,
  item.course.rawSchedule,
  day: item.slot.day,
  startMinutes: item.slot.startMinutes,
  endMinutes: item.slot.endMinutes,
);

/// [roomForSlot]과 같지만 강의실 글자와 시간표 원문으로 찾는다.
String roomAtTime(
  String room,
  String rawSchedule, {
  required Weekday day,
  required int startMinutes,
  required int endMinutes,
}) {
  final rooms = splitRooms(room);
  if (rooms.length <= 1) return room.trim();
  final slots = parseRawSchedule(rawSchedule);
  final index = slots.indexWhere(
    (s) =>
        s.day == day &&
        s.startMinutes == startMinutes &&
        s.endMinutes == endMinutes,
  );
  if (rooms.length != slots.length || index < 0) return room.trim();
  return rooms[index];
}

/// 강의실 글자를 `/`에서 강의실마다 나눈다. "강의/실습실"처럼 방 이름 안의 `/`일
/// 수 있으면(강의실로 보이지 않는 조각이 있으면) 나누지 않고 그대로 둔다.
List<String> splitRooms(String room) {
  final parts = [
    for (final part in room.split('/'))
      if (part.trim().isNotEmpty) part.trim(),
  ];
  final clear = parts.every(
    (p) => RegExp(r'\d|온라인|원격|미정').hasMatch(p) || buildingForRoom(p) != null,
  );
  return clear || parts.isEmpty ? parts : [room.trim()];
}

/// 시각과 강의실이 같은 요일끼리 묶은 수업 한 줄: ("월요일, 수요일", 시각, 강의실).
typedef ClassMeeting = ({String days, String time, String room});

/// 요일별 수업 시각과 강의실. 요일과 강의실의 짝을 확실히 알 수 없으면 짝짓지
/// 않고 [ClassMeeting.room]을 비운 채 강의실을 `unmatchedRooms`에 따로 담는다.
///
/// [roomSchedule]은 [room]과 같은 자료에서 온 강의시간이다. 강의실을 다른
/// 자료(강의계획서)에서 가져왔을 때 준다.
({List<ClassMeeting> meetings, List<String> unmatchedRooms}) classMeetings(
  String room,
  String rawSchedule, {
  String? roomSchedule,
}) {
  final rooms = splitRooms(room);
  final slots = parseRawSchedule(rawSchedule);
  final source = roomSchedule ?? rawSchedule;
  final sourceSlots = parseRawSchedule(source);
  final matched =
      slots.isNotEmpty &&
      (rooms.length <= 1 ||
          (rooms.length == sourceSlots.length &&
              slots.every(sourceSlots.contains)));
  final days = <({String time, String room}), List<String>>{};
  for (final slot in slots) {
    final key = (
      time: koreanTimeRange(slot.startMinutes, slot.endMinutes),
      room: matched
          ? roomAtTime(
              room,
              source,
              day: slot.day,
              startMinutes: slot.startMinutes,
              endMinutes: slot.endMinutes,
            )
          : '',
    );
    (days[key] ??= []).add('${weekdayLabelsMonFirst[slot.day.index]}요일');
  }
  return (
    meetings: [
      for (final MapEntry(:key, :value) in days.entries)
        (days: value.join(', '), time: key.time, room: key.room),
    ],
    unmatchedRooms: matched ? const [] : rooms,
  );
}

/// 강의실 글자에서 찾아가는 데 필요한 번호만 남긴다. 실제 시간표는 "공다A 411 -
/// 강의실(공용)"처럼 방 이름을 붙여 보내 좁은 칸에서는 번호가 밀려난다.
String shortRoom(String room) => room
    .split('/')
    .map((r) => r.split(RegExp(r'\s+-\s+')).first.trim())
    .where((r) => r.isNotEmpty)
    .join(', ');

/// 강의실 글자("인문학관 302", "인문관302호" 등)에서 숫자 앞 건물 이름을 떼어
/// 캠퍼스 건물을 찾는다. 못 찾으면 null.
CampusBuilding? buildingForRoom(String room) {
  final known = roomByCode(room);
  if (known != null) return buildingOfRoom(known);
  final compact = room.replaceAll(RegExp(r'\s+'), '');
  final prefix = RegExp(r'^[^\d\-]+').firstMatch(compact)?.group(0);
  if (prefix == null || prefix.isEmpty) return null;
  final name = _roomPrefixAliases[prefix] ?? prefix;
  for (final building in campusBuildings) {
    if (building.name.replaceAll(' ', '') == name.replaceAll(' ', '')) {
      return building;
    }
  }
  return null;
}

/// 검색어로 캠퍼스 건물·장소를 찾는다. 건물 이름에 검색어가 들어 있거나,
/// 줄임말("도서관", "사과관" 등)에 검색어가 들어 있으면 그 건물을 돌려준다.
/// 띄어쓰기는 무시한다.
List<CampusBuilding> buildingsMatching(String query) {
  final q = query.replaceAll(RegExp(r'\s+'), '');
  if (q.isEmpty) return const [];
  final aliased = {
    for (final MapEntry(:key, :value) in _roomPrefixAliases.entries)
      if (key.contains(q)) value.replaceAll(' ', ''),
  };
  return [
    for (final building in campusBuildings)
      if (building.name.replaceAll(' ', '').contains(q) ||
          aliased.contains(building.name.replaceAll(' ', '')))
        building,
  ];
}
