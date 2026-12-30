// 시간표 칸의 강의실: 실제 시간표처럼 번호 뒤에 방 이름이 붙어 와도 번호가 보인다.

import 'package:daejin_app/screens/home/widgets/class_sheet.dart';
import 'package:daejin_app/screens/timetable/grid_layout.dart';
import 'package:daejin_app/screens/timetable/models/planned_course.dart';
import 'package:daejin_app/screens/timetable/widgets/course_block.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:daejin_app/services/class_schedule_parser.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<String> textOf(WidgetTester tester, int slot, double width) async {
    const raw = '화09:00-10:15,목09:00-10:15';
    final course = PlannedCourse.fromCatalogItem(
      const CourseCatalogItem(
        seq: 1,
        courseCode: 'A',
        section: '01',
        courseName: '컴퓨터 개론',
        courseType: '교필',
        credit: 3,
        targetGrade: '1',
        professor: '',
        rawSchedule: raw,
        room: '공다A 411 - 강의실(공용)/공다B 412 - 마이크로컴퓨터실습실',
        isClosed: false,
        capacity: 0,
        waitlistCount: 0,
        enrollmentRatio: '',
      ),
    );
    final time = parseRawSchedule(raw)[slot];
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: width,
            height: 75,
            child: CourseBlock(
              layout: CourseBlockLayout(
                course: course,
                day: time.day,
                startMinutes: time.startMinutes,
                endMinutes: time.endMinutes,
              ),
              color: Colors.blue,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    return tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .join(' ');
  }

  testWidgets('그 시간의 강의실 번호만 보인다', (tester) async {
    for (final width in [48.0, 65.0, 340.0]) {
      final first = await textOf(tester, 0, width);
      expect(first, contains('411'), reason: '$width');
      expect(first, isNot(contains('공용')));
      expect(first, isNot(contains('412')));
      expect(await textOf(tester, 1, width), contains('412'));
    }
  });

  test('줄여 적은 강의실도 층을 안다', () {
    expect(floorOf('공다A 411'), '4층');
    expect(floorOf('공다 A107'), '1층');
    expect(floorOf('인102'), '1층');
    expect(floorOf('인119-1'), isNull);
  });
}
