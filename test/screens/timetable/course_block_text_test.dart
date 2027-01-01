// 짧은 수업 블록에서 과목명 줄이 반쯤 잘리지 않는지 확인한다.
import 'dart:io';

import 'package:daejin_app/screens/timetable/course_name_breaks.dart';
import 'package:daejin_app/screens/timetable/models/planned_course.dart';
import 'package:daejin_app/screens/timetable/widgets/course_block.dart';
import 'package:daejin_app/screens/timetable/widgets/course_result_tile.dart';
import 'package:daejin_app/screens/timetable/widgets/timetable_grid.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:daejin_app/utils/time_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

PlannedCourse _course(String schedule) => PlannedCourse.fromCatalogItem(
  CourseCatalogItem(
    seq: 1,
    courseCode: schedule,
    section: '01',
    courseName: '컴퓨터네트워크',
    courseType: '전필',
    credit: 3,
    targetGrade: '',
    professor: '김가상',
    rawSchedule: schedule,
    room: '인문관301',
    isClosed: false,
    capacity: 0,
    waitlistCount: 0,
    enrollmentRatio: '',
  ),
);

void main() {
  setUpAll(() async {
    // 테스트 기본 글꼴은 글자가 네모라 줄바꿈이 실제와 달라 앱 글꼴을 쓴다.
    final font = File('assets/fonts/Pretendard-Bold.otf');
    await (FontLoader(
      'Pretendard',
    )..addFont(font.readAsBytes().then((b) => ByteData.sublistView(b)))).load();
  });

  for (final (label, schedule, time) in [
    ('50분', '월10:00-10:50', null),
    ('1시간', '월10:00-11:00', null),
    ('1시간 15분', '월10:00-11:15', '10:00'),
    ('2시간', '월10:00-12:00', '10:00'),
  ]) {
    testWidgets('$label 수업은 토요일 열이 있어도 과목명 줄이 잘리지 않는다', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Pretendard'),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 334, // 390 폭 화면의 "시간표 만들기" 격자.
                child: TimetableGrid(
                  courses: [_course(schedule), _course('토13:00-16:00')],
                  pendingSlot: null,
                  onEmptyCellTap: (_, _) {},
                  onCourseTap: (_) {},
                ),
              ),
            ),
          ),
        ),
      );

      final name = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text('컴퓨터\n네트워크').first,
          matching: find.byType(RichText),
        ),
      );
      expect(name.maxLines, 2);
      // 시작 시각은 자리가 있을 때만 적는다.
      if (time != null) expect(find.text(time), findsOneWidget);
      // 필요한 높이만큼 자리를 받았다(모자라면 아래가 잘린다).
      expect(
        name.size.height,
        greaterThanOrEqualTo(name.getMaxIntrinsicHeight(name.size.width) - 0.5),
      );
      expect(tester.takeException(), isNull);
    });
  }

  Future<void> pumpOne(
    WidgetTester tester,
    String name,
    String room, {
    String schedule = '월10:00-11:15',
    double width = 356,
  }) async {
    final base = _course(schedule).toCatalogItem();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Pretendard'),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: width,
              child: TimetableGrid(
                courses: [
                  PlannedCourse.fromCatalogItem(
                    CourseCatalogItem(
                      seq: 1,
                      courseCode: base.courseCode,
                      section: '01',
                      courseName: name,
                      courseType: '전필',
                      credit: 3,
                      targetGrade: '',
                      professor: '김가상',
                      rawSchedule: schedule,
                      room: room,
                      isClosed: false,
                      capacity: 0,
                      waitlistCount: 0,
                      enrollmentRatio: '',
                    ),
                  ),
                ],
                pendingSlot: null,
                onEmptyCellTap: (_, _) {},
                onCourseTap: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  }

  testWidgets('과목명은 낱말에서 줄을 바꾸고 건물과 호수를 모두 보여 준다', (tester) async {
    await pumpOne(tester, '글쓰기와 표현', '인문학관 301');
    expect(find.text('글쓰기와\n표현'), findsOneWidget);
    expect(find.text('인문학관'), findsOneWidget);
    expect(find.text('301'), findsOneWidget);
  });

  testWidgets('자리가 모자라도 강의실 호수는 남긴다', (tester) async {
    await pumpOne(
      tester,
      '글로벌 비즈니스 커뮤니케이션',
      '산학협력관 1301',
      schedule: '월10:00-10:50',
    );
    expect(find.text('1301'), findsOneWidget);
  });

  testWidgets('휴대폰 폭에서 과목 칸에 시작과 끝 시각이 다 들어간다', (tester) async {
    // 375, 390, 402 폭 화면의 격자.
    for (final width in [355.0, 370.0, 382.0]) {
      await pumpOne(
        tester,
        '컴퓨터네트워크및보안',
        '공다B 401',
        schedule: '월13:30-14:59',
        width: width,
      );
      final time = find.text('13:30~14:59');
      expect(time, findsOneWidget, reason: '$width');
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(of: time, matching: find.byType(RichText)),
      );
      final right = tester.getTopLeft(time).dx + text.getMaxIntrinsicWidth(100);
      expect(
        right,
        lessThanOrEqualTo(
          // 왼쪽과 같은 여백(바깥 2, 안쪽 4)이 남는다.
          tester.getRect(find.byType(CourseBlock)).right - 6,
        ),
        reason: '$width',
      );
    }
  });

  testWidgets('칸이 넓은 태블릿에서는 시각과 강의실, 교수님을 함께 보여 준다', (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpOne(tester, '글쓰기와 표현', '인문학관 301', width: 1300);
    expect(find.text('글쓰기와 표현'), findsOneWidget);
    expect(find.text('10:00~11:15, 인문학관 301'), findsOneWidget);
    expect(find.text('김가상 교수님'), findsOneWidget);
  });

  test('학교가 준 시간 글자를 읽기 쉽게 바꾼다', () {
    expect(scheduleLabel('화10:45-12:00,목10:45-12:00'), '화목 10:45~12:00');
    expect(
      scheduleLabel('수13:00-14:15,금10:45-12:00'),
      '수 13:00~14:15, 금 10:45~12:00',
    );
    expect(scheduleLabel(' 미정 '), '미정');
  });

  test('붙여 쓴 과목명은 뜻이 통하는 자리에서 나눈다', () {
    List<String> pieces(String name) => [
      for (final p in courseNamePieces(name)) p.text,
    ];
    expect(pieces('객체지향자바'), ['객체지향', '자바']);
    expect(pieces('마이크로임베디드프로그래밍'), ['마이크로', '임베디드', '프로그래밍']);
    expect(pieces('컴퓨터네트워크및보안'), ['컴퓨터', '네트워크', '및보안']);
    expect(pieces('캡스톤디자인(소프트웨어공학)'), ['캡스톤', '디자인', '(소프트웨어', '공학)']);
    expect(pieces('채플'), ['채플']);
    // 어떤 이름도 글자가 빠지거나 바뀌지 않는다.
    for (final name in [
      '4차 산업혁명과 창의적 사고',
      '및',
      '영어(I)및(II)',
      '생물학개론2',
      '현대인의 삶',
      'C프로그래밍',
    ]) {
      expect(
        courseNamePieces(name)
            .map((p) => '${p.space ? ' ' : ''}${p.text}')
            .join(),
        name,
      );
    }
  });

  test('한 글자만 남기지 않고 고르게 나눈다', () {
    expect(
      wrapCourseName('가나다라마바', 5, (t) => t.length.toDouble(), splitLong: true),
      ['가나다', '라마바'],
    );
    expect(wrapCourseName('가나다라마바', 5, (t) => t.length.toDouble()), isNull);
  });

  test('수업 시간을 24시간으로 적는다', () {
    expect(timeRange(690, 809), '11:30~13:29');
    expect(timeRange(810, 899), '13:30~14:59');
    expect(timeRange(645, 720), '10:45~12:00');
    expect(timeRange(720, 770), '12:00~12:50');
  });
}
