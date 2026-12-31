// 홈 위쪽 카드: 긴 과목명과 강의실이 작은 폰과 큰 글자에서도 넘치지 않고, 줄여 적힌
// 강의실은 건물 이름으로 풀어 쓴다. 그림 단추는 앱에 있는 기능만 둔다.

import 'package:daejin_app/screens/campus_map/models/room_building.dart';
import 'package:daejin_app/screens/home/widgets/class_card.dart';
import 'package:daejin_app/screens/home/widgets/home_card.dart';
import 'package:daejin_app/screens/home/widgets/home_shortcuts.dart';
import 'package:daejin_app/screens/search/app_features.dart';
import 'package:daejin_app/services/class_schedule_parser.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

ClassCard _card(String name, String room, {required bool main, int now = 600}) {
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
  return ClassCard(
    item: todayClasses(
      courses: [course],
      now: DateTime(2026, 11, 3, 10),
    ).single,
    room: room,
    nowMinutes: now,
    main: main,
    destination: buildingForRoom(room),
    onTap: () {},
    onDirectionsTap: () {},
    onSyllabusTap: () {},
  );
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'SUIT'),
      home: Scaffold(body: SingleChildScrollView(child: child)),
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
  });

  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('긴 과목명도 넘치지 않는다(폭 $width, 글자 $scale배)', (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final now in [600, 660]) {
          await _pump(
            tester,
            Column(
              children: [
                HomeCardRow(
                  children: [
                    for (final main in [true, false])
                      _card(
                        '마이크로임베디드프로그래밍및실습',
                        '산학협력관및창업보육센터 1301',
                        main: main,
                        now: now,
                      ),
                  ],
                ),
                HomeShortcuts(links: const FeatureLinks(), onNotice: () {}),
              ],
            ),
          );
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  testWidgets('줄여 적힌 강의실은 건물 이름을 알려 준다', (tester) async {
    await _pump(
      tester,
      HomeCardRow(
        children: [
          _card('글쓰기', '인102', main: true),
          _card('진로설계', '공다A 414', main: false),
        ],
      ),
    );
    expect(find.text('10:45, 인문학관 102호'), findsOneWidget);
    expect(find.textContaining('공다A 414호\n'), findsOneWidget);
  });

  testWidgets('공지 단추는 홈이 넘긴 동작을 한다', (tester) async {
    var opened = 0;
    await _pump(
      tester,
      HomeShortcuts(links: const FeatureLinks(), onNotice: () => opened++),
    );
    await tester.tap(find.text('공지'));
    await tester.pumpAndSettle();
    expect(opened, 1);
  });
}
