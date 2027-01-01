import 'cafeteria_menu.dart';

/// 저녁이 끝나는 시각. 이때부터 오늘 대신 내일 메뉴를 보여 준다.
const int dinnerEndHour = 18;

/// 실제 학식 응답에 늘 끼어 있는 음료·김치·장아찌·밥 같은 곁들이.
/// 대표 메뉴를 고를 때 뺀다.
const _sideSuffixes = [
  '우유',
  '콜라',
  '사이다',
  '아이스티',
  '수염차',
  '귤피차',
  '수정과',
  '식혜',
  '김치',
  '깍두기',
  '단무지',
  '피클',
  '치킨무',
  '장아찌',
  '절임',
  '고추지',
  '오복채',
  '쌀밥',
];
const _sideContains = ['요플레', '요구르트', '주스'];
const _sideExact = {'밥', '사과', '귤', '배', '바나나'};

/// 대표 메뉴에서 뺄 곁들이 반찬·음료인지.
bool isSideDish(String dish) {
  final d = dish.trim();
  return _sideExact.contains(d) ||
      _sideSuffixes.any(d.endsWith) ||
      _sideContains.any(d.contains);
}

/// 메뉴 대신 "*크리스마스*"처럼 쉬는 날 표시만 적힌 칸인지.
bool isHolidayNotice(CafeteriaMenuItem item) =>
    item.dishes.isNotEmpty &&
    item.dishes.every((d) => d.startsWith('*') && d.endsWith('*'));

/// 곁들이를 뺀 메뉴. 다 곁들이면 받은 그대로.
List<String> mainDishes(List<String> dishes) {
  final mains = dishes.where((d) => !isSideDish(d)).toList();
  return mains.isEmpty ? dishes : mains;
}
