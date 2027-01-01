// 새 시간표: 과목마다 다른 색, 지금 시각의 빨간 줄.

import 'package:daejin_app/screens/timetable/models/planned_course.dart';
import 'package:daejin_app/screens/timetable/timetable_colors.dart';
import 'package:daejin_app/screens/timetable/widgets/timetable_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlannedCourse _course(String name, String schedule) => PlannedCourse(
  courseCode: name,
  section: '01',
  courseName: name,
  courseType: '전공선택',
  credit: 3,
  targetGrade: '1',
  professor: '홍길동',
  rawSchedule: schedule,
  room: '공학관501',
  enrollmentRatio: '10/30',
);

final _line = find.byKey(const ValueKey('timetable-now-line'));

Future<void> _pump(WidgetTester tester, {DateTime Function()? now}) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimetableGrid(
            courses: [
              _course('월요과목', '월09:00-10:30'),
              _course('수요과목', '수13:00-14:30'),
            ],
            pendingSlot: null,
            viewportHeight: 500,
            now: now,
            onCourseTap: (_) {},
            onEmptyCellTap: (_, _) {},
          ),
        ),
      ),
    );

void main() {
  test('색보다 과목이 많지 않으면 과목마다 색이 다르고, 같은 과목은 늘 같은 색이다', () {
    final keys = [
      for (var i = 0; i < timetableBlockPalette.length; i++) 'CSE$i-01',
    ];
    final colors = assignCourseColors(keys);
    expect(colors.values.toSet(), hasLength(keys.length));
    expect(assignCourseColors(keys), colors);
    // 색보다 많아도 멈추지 않고 색을 준다.
    expect(assignCourseColors([...keys, 'A', 'B']), hasLength(keys.length + 2));
  });

  testWidgets('지금 시각에 줄을 긋고, 1분이 지나면 옮기고, 격자 밖 시간이면 없다', (tester) async {
    var now = DateTime(2026, 11, 3, 10, 25);
    await _pump(tester, now: () => now);
    expect(find.text('10:25'), findsOneWidget);
    final before = tester.getCenter(find.text('10:25')).dy;

    now = DateTime(2026, 11, 3, 11, 25);
    await tester.pump(const Duration(seconds: 61));
    // 한 시간은 60.
    expect(tester.getCenter(find.text('11:25')).dy, before + 60);

    now = DateTime(2026, 11, 3, 23);
    await tester.pump(const Duration(seconds: 61));
    expect(_line, findsNothing);
  });

  testWidgets('시각 줄은 숫자만 적고, 읽어 줄 때는 "16시"라고 한다', (tester) async {
    await _pump(tester);
    expect(find.text('16'), findsOneWidget);
    expect(find.text('16시'), findsNothing);
    expect(tester.widget<Text>(find.text('16')).semanticsLabel, '16시');
  });
}
