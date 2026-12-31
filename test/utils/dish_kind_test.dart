// 메뉴 이름으로 음식 종류를 고르는지, 입체 그림 파일이 있는지 본다.

import 'dart:io';

import 'package:daejin_app/screens/home/widgets/home_object.dart';
import 'package:daejin_app/utils/dish_kind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const expected = {
    '순살감자탕': 'stew',
    '뼈해장국': 'stew',
    '김치찌개': 'stew',
    '김치국밥': 'stew',
    '콩나물해장국': 'clear_soup',
    '나주곰탕': 'clear_soup',
    '쇠고기무국': 'clear_soup',
    '설렁탕(소면)': 'clear_soup',
    '된장찌개': 'doenjang',
    '미소된장국': 'doenjang',
    '전복죽': 'soup',
    '얼큰육개장칼국수': 'red_noodle',
    '새우튀김우동': 'noodle_soup',
    '크런치야끼우동': 'fried_noodle',
    '비빔냉면': 'bibim_noodle',
    '옛날짜장면': 'black_noodle',
    '나폴리탄파스타': 'pasta',
    '제육볶음': 'stir_fry',
    '제육덮밥': 'stir_fry',
    '춘천닭갈비': 'stir_fry',
    '어묵볶음': 'grill',
    '소불고기': 'grill',
    '연어덮밥': 'rice_bowl',
    '치킨마요덮밥': 'rice_bowl',
    '전주비빔밥': 'bibimbap',
    '김치볶음밥': 'fried_rice',
    '치킨카레': 'curry',
    '고등어구이': 'fish',
    '전주비빔삼각김밥': 'gimbap',
    '크랜베리치킨샌드위치': 'sandwich',
    '불고기버거': 'burger',
    '군만두': 'dumpling',
    '닭가슴살샐러드': 'salad',
    '돈까스+우동': 'cutlet',
    '왕등심돈까스 정식': 'cutlet',
    '중국식볶음밥': 'fried_rice',
    '중국식냉채': 'rice',
    '쌀밥': 'rice',
  };

  for (final MapEntry(key: dish, value: art) in expected.entries) {
    test('$dish 종류는 $art', () => expect(dishKind(dish), art));
  }

  test('고를 수 있는 그림은 모두 파일이 있다', () {
    for (final object in HomeObject.values) {
      final name = object == HomeObject.idCard ? 'id_card' : object.name;
      expect(
        File('assets/images/objects/$name.webp').existsSync(),
        isTrue,
        reason: name,
      );
    }
  });
}
