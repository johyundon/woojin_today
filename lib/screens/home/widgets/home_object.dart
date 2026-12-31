import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../utils/dish_kind.dart';
import '../../../utils/school_break.dart';

/// 홈과 다른 탭의 칸에 놓는 입체 그림(assets/images/objects).
///
/// Microsoft Fluent Emoji 3D를 키운 것이다(MIT, objects/LICENSE.txt). 책 읽는 우진이
/// ([woojinReading])만 앱 캐릭터를 따로 그린 것이다.
enum HomeObject {
  school,
  backpack,
  coffee,
  couch,
  woojinReading,
  calendar,
  pencil,
  mic,
  books,
  chart,
  card,
  cap,
  pin,
  party,
  curry,
  rice,
  bento,
  noodle,
  pasta,
  stew,
  burger,
  sandwich,
  salad,
  meat,
  gimbap,
  dumpling,
  chicken,
  pan,
  bowl,
  fish,
  map,
  megaphone,
  speech,
  weather,
  folder,
  trophy,
  coin,
  idCard,
  snowman,
  beach,
  house;

  /// 일정 제목에 어울리는 그림. 이미 화면에 있는 그림([used])이면 다른 것으로 바꾼다.
  factory HomeObject.forEvent(String title, {Set<HomeObject> used = const {}}) {
    final object = HomeObject._matching(title);
    return used.contains(object)
        ? const [
            calendar,
            pin,
            pencil,
            books,
          ].firstWhere((o) => !used.contains(o))
        : object;
  }

  factory HomeObject._matching(String title) {
    bool has(String words) => RegExp(words).hasMatch(title);
    if (has('등록금|장학|납부')) return card;
    if (has('성적|학점')) return chart;
    if (has('졸업|학위|복수전공|부전공|자격증')) return cap;
    if (has('시험|고사|퀴즈')) return books;
    if (has('발표')) return mic;
    if (has('과제|리포트|레포트|보고서|제출')) return pencil;
    if (has('개강|입학|오리엔테이션')) return backpack;
    if (isHoliday(title) || has('축제|행사|체전')) return party;
    if (has('수강|신청|접수|복학|방학|종강|학기')) return calendar;
    return pin;
  }

  /// 학식 메뉴에 어울리는 그림. 딱 맞는 것이 없으면 밥그릇.
  factory HomeObject.forDish(String dish) => switch (dishKind(dish)) {
    'curry' => curry,
    'pasta' => pasta,
    'burger' => burger,
    'sandwich' => sandwich,
    'salad' => salad,
    'dumpling' => dumpling,
    'gimbap' => gimbap,
    'black_noodle' ||
    'noodle_soup' ||
    'red_noodle' ||
    'bibim_noodle' ||
    'fried_noodle' => noodle,
    'stew' || 'doenjang' || 'clear_soup' => stew,
    'soup' => bowl,
    'cutlet' when RegExp('치킨|닭|깐풍기|텐더|너겟').hasMatch(dish) => chicken,
    'cutlet' || 'grill' => meat,
    'stir_fry' || 'fried_rice' => pan,
    'fish' => fish,
    _ => RegExp('도시락|정식').hasMatch(dish) ? bento : rice,
  };

  /// assets/images/objects 안의 파일 이름.
  String get asset => switch (this) {
    idCard => 'id_card',
    woojinReading => 'woojin_reading',
    _ => name,
  };
}

/// [HomeObject] 그림과 바닥에 지는 그림자.
class HomeObjectImage extends StatelessWidget {
  const HomeObjectImage(this.object, {super.key, required this.size});

  final HomeObject object;
  final double size;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      'assets/images/objects/${object.asset}.webp',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
    return Stack(
      children: [
        Transform.translate(
          offset: Offset(0, size * 0.08),
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: size * 0.05,
              sigmaY: size * 0.05,
              tileMode: TileMode.decal,
            ),
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(
                Color(0x40282010),
                BlendMode.srcIn,
              ),
              child: image,
            ),
          ),
        ),
        image,
      ],
    );
  }
}
