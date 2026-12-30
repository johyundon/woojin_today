import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 그림마다 메뉴 이름에 들어 있을 말. 학교는 음식 사진을 주지 않아,
/// 음식 종류만 알 수 있는 그림을 대신 쓴다. 한 글자는 이름이 그 글자로
/// 끝날 때만 맞는 것으로 본다('중국식'의 '국'은 국이 아니다).
const _wordsByArt = <String, List<String>>{
  'cutlet': [
    '돈까스', '돈가스', '까스', '카츠', '커틀릿', '튀김', '가라아게', '탕수육', //
    '치킨', '강정', '통닭', '깐풍기', '너겟', '텐더',
  ],
  'pasta': ['파스타', '스파게티', '리조또', '리조토', '라자냐'],
  'black_noodle': ['짜장면', '자장면', '짜장', '자장', '짜파게티'],
  'noodle_soup': [
    '우동', '라면', '국수', '칼국수', '수제비', '쌀국수', '냉면', '라멘', '소바', '모밀', //
  ],
  'red_noodle': ['짬뽕', '육개장칼국수'],
  'bibim_noodle': ['비빔면', '비빔국수', '비빔냉면', '비빔막국수', '쫄면'],
  'fried_noodle': ['야끼우동', '볶음우동', '야끼소바', '볶음면', '팟타이'],
  'stew': [
    '찌개', '전골', '육개장', '순두부', '짜글이', '떡볶이', '감자탕', '마라탕', '매운탕', //
    '해물탕', '알탕', '추어탕', '꽃게탕', '닭볶음탕', '닭도리탕', '해장국', '짬뽕밥', '마파두부',
  ],
  'doenjang': ['된장찌개', '된장국', '청국장', '미소국', '미소장국', '장국', '비지찌개'],
  'clear_soup': [
    '국', '탕', '국밥', '곰탕', '설렁탕', '삼계탕', '갈비탕', '백숙', '샤브샤브', //
    '콩나물해장국', '황태해장국', '북어해장국',
  ],
  'soup': ['죽', '스프', '수프'],
  'stir_fry': ['제육', '제육볶음', '닭갈비', '두루치기', '주물럭'],
  'grill': [
    '볶음', '불고기', '갈비', '찜', '조림', '구이', '보쌈', '수육', '족발', '스테이크', //
    '함박', '장조림', '바베큐',
  ],
  'fish': [
    '고등어', '고등어구이', '고등어조림', '갈치구이', '갈치조림', '삼치구이', '생선구이', //
    '연어구이', '가자미구이', '임연수구이', '꽁치구이', '코다리조림', '코다리찜',
  ],
  'rice_bowl': ['덮밥', '부타동', '규동', '가츠동', '오야꼬동', '컵밥'],
  'bibimbap': ['비빔밥'],
  'fried_rice': ['볶음밥', '오므라이스', '필라프'],
  'curry': ['카레', '커리', '카레라이스', '카레덮밥', '하이라이스'],
  'gimbap': ['김밥', '주먹밥', '유부초밥', '초밥', '롤'],
  'sandwich': ['샌드위치', '토스트'],
  'burger': ['버거', '베이글'],
  'dumpling': ['만두', '딤섬'],
  'salad': ['샐러드'],
};

/// 빨간 양념이라고 볼 말. 같은 국수, 국, 볶음이라도 색이 다르다.
const _spicyWords = [
  '김치', '고추장', '매콤', '매운', '얼큰', '불닭', '제육', '육개장', '마파', '짬뽕', //
  '오징어', '낙지', '쭈꾸미', '주꾸미',
];

/// 빨간 양념일 때 대신 쓸 그림.
const _spicyArt = {
  'noodle_soup': 'red_noodle',
  'clear_soup': 'stew',
  'grill': 'stir_fry',
  'rice_bowl': 'stir_fry',
};

/// [dish]에 어울리는 그림 이름. 맞는 말이 없으면 밥 그림이다.
///
/// 우리말 음식 이름은 끝말이 음식 종류라서("새우튀김우동"은 우동), 가장 뒤에서
/// 끝나는 말을 고르고, 끝이 같으면 긴 말을 고른다("감자탕"은 탕보다 감자탕).
String dishArtName(String dish) {
  final bare = dish.replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ');
  final name = bare
      .split(RegExp(r'[*+&,/]'))
      .map((s) => s.trim())
      .firstWhere((s) => s.isNotEmpty, orElse: () => dish.trim());
  var art = 'rice';
  var end = 0;
  var length = 0;
  for (final MapEntry(key: candidate, value: words) in _wordsByArt.entries) {
    for (final word in words) {
      final at = name.lastIndexOf(word);
      if (at < 0) continue;
      final wordEnd = at + word.length;
      if (word.length == 1 && wordEnd != name.length) continue;
      if (wordEnd > end || (wordEnd == end && word.length > length)) {
        art = candidate;
        end = wordEnd;
        length = word.length;
      }
    }
  }
  final spicy = _spicyArt[art];
  return spicy != null && _spicyWords.any(name.contains) ? spicy : art;
}

/// 메뉴 이름에 맞춘 접시 그림.
class DishArt extends StatelessWidget {
  const DishArt({super.key, required this.dish, required this.size});

  final String dish;
  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/images/dishes/${dishArtName(dish)}.svg',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}
