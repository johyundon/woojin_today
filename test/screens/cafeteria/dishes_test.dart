// 학식의 대표 메뉴를 고를 때 곁들이를 빼는 규칙.

import 'package:daejin_app/screens/cafeteria/models/dishes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('실제 학식에 나온 음료·김치·피클·밥은 곁들이로 본다', () {
    for (final side in [
      '주스', '사과주스', '콜라', '초코우유', '바이요요플레사과', '요구르트', //
      '배추김치', '깍두기', '단무지', '피클', '블루베리무피클', '치킨무',
      '마늘쫑장아찌', '갓절임', '미니고추지', '오복채', '쌀밥', '옥수수수염차',
    ]) {
      expect(isSideDish(side), isTrue, reason: side);
    }
    for (final main in ['참치김치찌개', '김치전', '불향제육덮밥', '왕등심돈까스', '설렁탕', '김가루밥']) {
      expect(isSideDish(main), isFalse, reason: main);
    }
  });

  test('곁들이를 빼고 대표 메뉴만 남기고, 다 곁들이면 그대로 둔다', () {
    expect(mainDishes(['김치찌개', '쌀밥', '깍두기']), ['김치찌개']);
    expect(mainDishes(['주스', '우유']), ['주스', '우유']);
  });
}
