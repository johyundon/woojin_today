// 짧은 수업 블록에서 과목명 줄이 반쯤 잘리지 않는지 확인한다.
import 'dart:io';

import 'package:daejin_app/screens/timetable/models/planned_course.dart';
import 'package:daejin_app/screens/timetable/widgets/course_result_tile.dart';
import 'package:daejin_app/screens/timetable/widgets/timetable_grid.dart';
import 'package:daejin_app/services/class_schedule_parser.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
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

  for (final (label, schedule, nameLines) in [
    ('50분', '월10:00-10:50', 1),
    ('1시간', '월10:00-11:00', 2),
    ('1시간 15분', '월10:00-11:15', 3),
    ('2시간', '월10:00-12:00', 3),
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
          of: find.text('컴퓨터네트워크').first,
          matching: find.byType(RichText),
        ),
      );
      expect(name.maxLines, nameLines);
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
    Weekday? onlyDay,
  }) async {
    final base = _course(schedule).toCatalogItem();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Pretendard'),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 362,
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
                onlyDay: onlyDay,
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

  testWidgets('"오늘" 보기는 시각과 강의실, 교수님을 함께 보여 준다', (tester) async {
    await pumpOne(tester, '글쓰기와 표현', '인문학관 301', onlyDay: Weekday.mon);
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
}
