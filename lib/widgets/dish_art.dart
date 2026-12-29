import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 메뉴 이름에 들어 있으면 그 그림을 쓴다. 위에서부터 먼저 맞는 것을 고른다.
/// 학교는 음식 사진을 주지 않아, 음식 종류만 알 수 있는 그림을 대신 쓴다.
const _artByWord = <(String, List<String>)>[
  ('cutlet', ['돈까스', '돈가스', '까스', '커틀릿', '튀김', '가라아게', '탕수육', '치킨', '강정']),
  ('pasta', ['파스타', '스파게티', '리조또', '라자냐']),
  ('black_noodle', ['짜장', '자장', '짜파게티']),
  (
    'noodle_soup',
    ['우동', '라면', '국수', '짬뽕', '칼국수', '수제비', '쌀국수', '냉면', '라멘', '소바'],
  ),
  ('stew', ['찌개', '전골', '육개장', '순두부', '마라탕', '떡볶이', '짜글이']),
  ('soup', ['국밥', '곰탕', '설렁탕', '삼계탕', '갈비탕', '국', '탕', '죽', '스프', '수프']),
  ('stir_fry', ['볶음', '제육', '불고기', '닭갈비', '덮밥', '비빔밥', '카레', '찜', '조림', '구이']),
];

/// [dish]에 어울리는 그림 이름. 맞는 말이 없으면 밥 그림이다.
String dishArtName(String dish) {
  for (final (art, words) in _artByWord) {
    if (words.any(dish.contains)) return art;
  }
  return 'rice';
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
