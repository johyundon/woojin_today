// 홈의 세 칸: 긴 강의실과 일정이 작은 폰과 큰 글자에서도 넘치지 않고, 내용에 맞는
// 그림이 나온다.

import 'package:daejin_app/screens/campus_map/models/room_building.dart';
import 'package:daejin_app/screens/home/widgets/home_object.dart';
import 'package:daejin_app/screens/home/widgets/class_text.dart';
import 'package:daejin_app/screens/home/widgets/home_view.dart';
import 'package:daejin_app/services/class_schedule_parser.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

HomeHero _hero(
  String name,
  String room, {
  int now = 600,
  int? walk,
  VoidCallback? onTap,
  VoidCallback? onDirections,
}) {
  final course = CourseCatalogItem(
    seq: 1,
    courseCode: name,
    section: '01',
    courseName: name,
    courseType: '전필',
    credit: 3,
    targetGrade: '1',
    professor: '홍길동',
    rawSchedule: '화10:45-12:00',
    room: room,
    isClosed: false,
    capacity: 40,
    waitlistCount: 0,
    enrollmentRatio: '0',
  );
  return classHero(
    item: todayClasses(
      courses: [course],
      now: DateTime(2026, 11, 3, 10),
    ).single,
    room: room,
    nowMinutes: now,
    building: buildingForRoom(room),
    walk: walk,
    seasonal: false,
    onTap: onTap ?? () {},
    onDirections: onDirections ?? () {},
  );
}

Future<void> _pump(
  WidgetTester tester,
  HomeHero hero, {
  String title = '글쓰기 과제',
  int more = 0,
  VoidCallback? onTile,
}) async {
  HomeTile tile(String label) => HomeTile(
    label: label,
    title: title,
    more: more,
    object: HomeObject.forEvent(title),
    onTap: onTile ?? () {},
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'Pretendard'),
      home: Scaffold(
        body: HomeView(
          now: DateTime(2026, 11, 3, 10),
          hero: hero,
          tiles: (tile('오늘까지'), tile('내일')),
          onDateTap: () {},
          hasNewNotice: false,
          onNoticeTap: () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Pretendard');
    for (final w in ['Medium', 'SemiBold', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/Pretendard-$w.otf'));
    }
    await loader.load();
    final home = FontLoader('Pretendard');
    for (final w in ['Medium', 'SemiBold', 'Bold']) {
      home.addFont(rootBundle.load('assets/fonts/Pretendard-$w.otf'));
    }
    await home.load();
  });

  for (final (size, scale) in [
    (const Size(320, 500), 1.3),
    (const Size(390, 760), 1.0),
    (const Size(950, 600), 1.3),
  ]) {
    testWidgets('긴 과목명도 넘치지 않고 버튼이 화면 안에 있다($size, 글자 $scale배)', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
        tester,
        _hero('마이크로임베디드프로그래밍및실습', '산학협력관및창업보육센터 1301', walk: 9),
        title: '졸업예정자 복수전공 인정신청 및 자격증 발급 신청',
        more: 2,
      );
      expect(tester.takeException(), isNull);
      final action = find.text('길찾기, 걸어서 9분');
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      final box = tester.getRect(action);
      expect(box.left >= 0 && box.right <= size.width, isTrue);
    });
  }

  testWidgets('방학 칸은 남은 날을 크게, 지난 만큼을 막대로 보여 준다', (tester) async {
    await _pump(
      tester,
      HomeHero(
        label: '겨울방학 남은 날',
        title: '35일 남았어요',
        count: (35, '일'),
        period: (passed: 0.5, start: '12월 21일', end: '2월 28일'),
        object: HomeObject.snowman,
        onTap: () {},
      ),
    );
    expect(find.text('35일', findRichText: true), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('35일 남았어요')), findsOneWidget);
    expect(find.text('12월 21일'), findsOneWidget);
    final bar = find.byType(FractionallySizedBox);
    expect(tester.widget<FractionallySizedBox>(bar).widthFactor, 0.5);
    // 눈사람은 막대에 가리지 않고 그 위에 선다.
    final picture = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is HomeObjectImage && w.object == HomeObject.snowman,
      ),
    );
    expect(picture.top, lessThan(tester.getRect(bar).top - 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('큰 칸, 길찾기, 작은 칸을 누르면 각각 알맞은 곳으로 간다', (tester) async {
    final taps = <String>[];
    await _pump(
      tester,
      _hero(
        '글쓰기',
        '인102',
        walk: 9,
        onTap: () => taps.add('설명'),
        onDirections: () => taps.add('길찾기'),
      ),
      onTile: () => taps.add('일정'),
    );
    for (final text in ['인문학관 102호', '길찾기, 걸어서 9분', '오늘까지']) {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }
    expect(taps, ['설명', '길찾기', '일정']);
  });

  test('수업 전에는 시작까지, 수업 중에는 끝날 때까지 남은 시간을 알린다', () {
    final before = _hero('글쓰기', '인102', now: 625, walk: 9);
    expect(before.label, '다음 수업 20분 뒤 시작');
    expect(before.title, '인문학관 102호');
    expect(before.detail, '오전 10시 45분 글쓰기');
    expect(before.action, '길찾기, 걸어서 9분');
    final inClass = _hero('글쓰기', '인102', now: 670, walk: 9);
    expect(inClass.label, '지금 수업 중, 남은 시간');
    expect(inClass.count, (50, '분'));
    expect(inClass.detail, '글쓰기\n인문학관 102호');
    expect(inClass.period!.passed, closeTo(25 / 75, 0.001));
    expect(inClass.period!.end, '오후 12시 끝');
    // 강의실을 모르면 과목 이름을 크게 적는다.
    expect(_hero('글쓰기', '').title, '글쓰기');
  });

  test('일정과 학식에 어울리는 그림을 고른다', () {
    expect(HomeObject.forEvent('2학기 성적 이의신청'), HomeObject.chart);
    expect(HomeObject.forEvent('등록금 납부'), HomeObject.card);
    expect(HomeObject.forEvent('수강신청'), HomeObject.calendar);
    expect(HomeObject.forEvent('치과'), HomeObject.pin);
    expect(
      HomeObject.forEvent('1학기 개강', used: {HomeObject.backpack}),
      HomeObject.calendar,
    );
    expect(HomeObject.forDish('카레라이스'), HomeObject.curry);
    expect(HomeObject.forDish('짜장면'), HomeObject.noodle);
    expect(HomeObject.forDish('된장찌개'), HomeObject.stew);
    expect(HomeObject.forDish('제육볶음'), HomeObject.pan);
  });

  test('줄여 적힌 강의실은 건물 이름을 알려 준다', () {
    final short = placeLabel('공다A 414', buildingForRoom('공다A 414'));
    expect(short, startsWith('공다A 414호, '));
    expect(placeLabel('', null), isNull);
  });
}
