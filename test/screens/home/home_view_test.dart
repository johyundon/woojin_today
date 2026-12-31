// 홈의 캠퍼스 그림과 말: 긴 과목명과 강의실이 작은 폰과 큰 글자에서도 넘치지 않고,
// 때와 계절에 맞는 그림이 나온다.

import 'package:daejin_app/screens/campus_map/models/room_building.dart';
import 'package:daejin_app/screens/home/widgets/campus_scene.dart';
import 'package:daejin_app/screens/home/widgets/class_text.dart';
import 'package:daejin_app/screens/home/widgets/home_view.dart';
import 'package:daejin_app/services/class_schedule_parser.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

HomeMessage _message(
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
  return classMessage(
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
  HomeMessage message, {
  String? due,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'SUIT'),
      home: Scaffold(
        body: HomeView(
          now: DateTime(2026, 11, 3, 10),
          message: message,
          due: due,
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
    final loader = FontLoader('SUIT');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      loader.addFont(rootBundle.load('assets/fonts/SUIT-$w.otf'));
    }
    await loader.load();
    await (FontLoader(
      'Gothic A1',
    )..addFont(rootBundle.load('assets/fonts/GothicA1-Light.ttf'))).load();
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
        _message('마이크로임베디드프로그래밍및실습', '산학협력관및창업보육센터 1301', walk: 9),
        due: '마이크로임베디드프로그래밍 실습 보고서 내기 외 2개, 내일까지예요',
      );
      expect(tester.takeException(), isNull);
      final action = find.text('걸어서 9분, 길찾기');
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      final box = tester.getRect(action);
      expect(box.left >= 0 && box.right <= size.width, isTrue);
    });
  }

  testWidgets('큰 글과 강의실, 우진이 말풍선을 누르면 각각 알맞은 곳으로 간다', (tester) async {
    final taps = <String>[];
    await _pump(
      tester,
      _message(
        '글쓰기',
        '인102',
        walk: 9,
        onTap: () => taps.add('설명'),
        onDirections: () => taps.add('길찾기'),
      ),
    );
    expect(find.text('10시 36분에 나가면 딱 맞아요'), findsOneWidget);
    for (final text in ['글쓰기', '인문학관 102호', '걸어서 9분, 길찾기']) {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }
    expect(taps, ['설명', '길찾기', '길찾기']);
  });

  test('걸어갈 시간이 모자라면 지금 나가라고 하고, 수업 중이면 끝나는 때를 알린다', () {
    expect(_message('글쓰기', '인102', now: 640, walk: 9).detail, '지금 나가야 해요');
    final inClass = _message('글쓰기', '인102', now: 670, walk: 9);
    expect(inClass.title.$2, '지금 수업 중');
    expect(inClass.detail, '50분 뒤에 끝나요');
    expect(inClass.action, '길찾기');
  });

  test('줄여 적힌 강의실은 건물 이름을 알려 준다', () {
    final short = placeLabel('공다A 414', buildingForRoom('공다A 414'));
    expect(short, startsWith('공다A 414호, '));
    expect(placeLabel('', null), isNull);
  });

  test('낮과 밤, 겨울에 맞는 그림을 고른다', () {
    expect(CampusSceneTone.at(DateTime(2026, 3, 2, 6)), CampusSceneTone.day);
    expect(CampusSceneTone.at(DateTime(2026, 3, 2, 18)), CampusSceneTone.night);
    expect(
      CampusSceneTone.at(DateTime(2026, 12, 1, 17, 59)),
      CampusSceneTone.snowDay,
    );
    expect(
      CampusSceneTone.at(DateTime(2027, 2, 28, 5)),
      CampusSceneTone.snowNight,
    );
  });
}
