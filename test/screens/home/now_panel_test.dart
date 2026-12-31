// 홈 맨 위 수업 칸과 목록: 긴 과목명과 강의실이 작은 폰과 큰 글자에서도 넘치지 않고,
// 줄여 적힌 강의실은 건물 이름으로 풀어 쓴다.

import 'package:daejin_app/screens/campus_map/models/room_building.dart';
import 'package:daejin_app/screens/home/widgets/now_panel.dart';
import 'package:daejin_app/screens/home/widgets/today_row.dart';
import 'package:daejin_app/services/class_schedule_parser.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

NextClassPanel _panel(String name, String room, {int now = 600}) {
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
  return NextClassPanel(
    item: todayClasses(
      courses: [course],
      now: DateTime(2026, 11, 3, 10),
    ).single,
    room: room,
    nowMinutes: now,
    color: Colors.blue,
    destination: buildingForRoom(room),
    onTap: () {},
    onDirectionsTap: () {},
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
                _panel('마이크로임베디드프로그래밍및실습', '산학협력관및창업보육센터 1301', now: now),
                TodayRow(
                  when: '오늘까지',
                  color: Colors.red,
                  title: '마이크로임베디드프로그래밍및실습',
                  detail: '산학협력관및창업보육센터 1301호',
                  onTap: () {},
                ),
              ],
            ),
          );
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  testWidgets('줄여 적힌 강의실은 건물 이름을 알려 준다', (tester) async {
    await _pump(tester, _panel('글쓰기', '인102'));
    expect(find.text('10:45, 인문학관 102호'), findsOneWidget);
    final short = placeLabel('공다A 414', buildingForRoom('공다A 414'));
    expect(short, startsWith('공다A 414호, '));
    expect(placeLabel('', null), isNull);
  });
}
