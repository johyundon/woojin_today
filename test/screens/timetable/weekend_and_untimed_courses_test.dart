// 토·일 수업과 요일·시각이 없는 과목(온라인 등)이 시간표 격자에서 빠지지 않는지
// 확인한다.
import 'package:daejin_app/screens/timetable/grid_layout.dart';
import 'package:daejin_app/screens/timetable/models/planned_course.dart';
import 'package:daejin_app/screens/timetable/widgets/course_block.dart';
import 'package:daejin_app/screens/timetable/widgets/timetable_grid.dart';
import 'package:daejin_app/services/class_schedule_parser.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlannedCourse _course(
  String name,
  String schedule, {
  String room = '가상관 101',
}) => PlannedCourse.fromCatalogItem(
  CourseCatalogItem(
    seq: 1,
    courseCode: name,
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
);

final _weekday = _course('평일과목', '월10:00-11:00');
final _saturday = _course('토요과목', '토10:00-13:00');
final _sunday = _course('일요과목', '일10:00-13:00');
final _online = _course('온라인과목', '', room: '온라인');
final _unknown = _course('미정과목', '');

Future<void> _pump(
  WidgetTester tester,
  List<PlannedCourse> courses, {
  PlannedCourse? preview,
  void Function(Weekday, int)? onCell,
  ValueChanged<PlannedCourse>? onTap,
  ValueChanged<PlannedCourse>? onRemove,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 360,
          child: TimetableGrid(
            courses: courses,
            pendingSlot: null,
            previewCourse: preview,
            onEmptyCellTap: onCell ?? (_, _) {},
            onCourseTap: onTap ?? (_) {},
            onCourseRemove: onRemove,
          ),
        ),
      ),
    ),
  ),
);

void main() {
  test('평일 과목뿐이면 월~금, 주말 수업이 있으면 그 요일까지 늘어난다', () {
    expect(gridWeekdaysFor([]), gridWeekdays);
    expect(gridWeekdaysFor([_weekday, _online]), gridWeekdays);
    expect(gridWeekdaysFor([_saturday]).last, Weekday.sat);
    expect(gridWeekdaysFor([_saturday, _sunday]), Weekday.values);
  });

  testWidgets('평일 과목뿐이면 토·일 열과 시간 없는 과목 줄이 없다', (tester) async {
    await _pump(tester, [_weekday]);
    expect(find.text('금'), findsOneWidget);
    expect(find.text('토'), findsNothing);
    expect(find.textContaining('시간 미정'), findsNothing);
  });

  testWidgets('토요일 수업이 토요일 열 안에 그려진다', (tester) async {
    await _pump(tester, [_weekday, _saturday]);
    expect(find.text('일'), findsNothing);
    final block = tester.getRect(find.byType(CourseBlock).last);
    final label = tester.getCenter(find.text('토'));
    expect(label.dx, inInclusiveRange(block.left, block.right));
    expect(tester.takeException(), isNull);
  });

  testWidgets('토요일 빈칸을 누르면 토요일로 전달된다', (tester) async {
    Weekday? day;
    await _pump(tester, [_saturday], onCell: (d, _) => day = d);
    final x = tester.getCenter(find.text('토')).dx;
    await tester.tapAt(
      Offset(x, tester.getCenter(find.text('8').first).dy + 10),
    );
    expect(day, Weekday.sat);
  });

  testWidgets('아직 담지 않은 토요일 과목도 미리보기 자리가 보인다', (tester) async {
    await _pump(tester, [_weekday], preview: _saturday);
    expect(find.text('토'), findsOneWidget);
    expect(find.byType(CourseSlotPreview), findsOneWidget);
  });

  testWidgets('시간이 없는 과목은 격자 위에 보이고, 누르고 뺄 수 있다', (tester) async {
    final tapped = <String>[];
    final removed = <String>[];
    await _pump(
      tester,
      [_weekday, _online, _unknown],
      onTap: (c) => tapped.add(c.courseName),
      onRemove: (c) => removed.add(c.courseName),
    );

    expect(find.text('온라인 · 온라인과목'), findsOneWidget);
    expect(find.text('시간 미정 · 미정과목'), findsOneWidget);
    await tester.tap(find.text('온라인 · 온라인과목'));
    final remove = find.byKey(ValueKey('course-remove-${_unknown.key}'));
    await tester.ensureVisible(remove); // 옆으로 넘기면 나온다.
    await tester.pump();
    await tester.tap(remove);
    expect(tapped, ['온라인과목']);
    expect(removed, ['미정과목']);
  });

  testWidgets('시간 없는 과목 줄이 생겨도 격자 전체 높이는 그대로다', (tester) async {
    await _pump(tester, [_weekday]);
    final before = tester.getSize(find.byType(TimetableGrid)).height;
    await _pump(tester, [_weekday, _online]);
    expect(tester.getSize(find.byType(TimetableGrid)).height, before);
  });
}
