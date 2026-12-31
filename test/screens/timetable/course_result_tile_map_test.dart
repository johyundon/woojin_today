// "시간표 만들기" 시트에서 펼친 과목 칸에 강의실 건물 "강의실 위치 보기"가
// 나오는지 확인한다. 전에는 이 버튼이 11/15부터 열리지 않는 옛 과목 상세
// 팝업에만 있어서, 시간표에서 지도로 갈 길이 없었다(2026-12-10).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:daejin_app/screens/timetable/widgets/course_result_tile.dart';
import 'package:daejin_app/services/course_catalog_service.dart';

CourseCatalogItem _course(String room) => CourseCatalogItem(
  seq: 1,
  courseCode: '123456',
  section: '01',
  courseName: '객체지향자바',
  courseType: '전선',
  credit: 3,
  targetGrade: '3',
  professor: '교수',
  rawSchedule: '목10:00-13:00',
  room: room,
  isClosed: false,
  capacity: 45,
  waitlistCount: 20,
  enrollmentRatio: '0',
);

Future<void> _pump(
  WidgetTester tester,
  String room, {
  required bool expanded,
  ValueChanged<String>? onShowOnMap,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: CourseResultTile(
        course: _course(room),
        expanded: expanded,
        alreadyAdded: true,
        onTap: () {},
        onAdd: () {},
        onViewSyllabus: () {},
        onShowOnMap: onShowOnMap,
      ),
    ),
  ),
);

void main() {
  testWidgets('건물이 하나면 "강의실 위치 보기" 하나가 나오고 누르면 건물을 알려 준다', (tester) async {
    final shown = <String>[];
    await _pump(tester, '공다B 410', expanded: true, onShowOnMap: shown.add);

    expect(find.text('강의실 위치 보기'), findsOneWidget);
    await tester.tap(find.text('강의실 위치 보기'));
    expect(shown, ['공대 다동']);
  });

  testWidgets('담은 과목·강의계획서·강의실 위치 보기가 한 줄에 나란히 있다', (tester) async {
    await _pump(tester, '공다B 410', expanded: true, onShowOnMap: (_) {});

    final y = tester.getCenter(find.text('담은 과목')).dy;
    expect(tester.getCenter(find.text('강의계획서')).dy, y);
    expect(tester.getCenter(find.text('강의실 위치 보기')).dy, y);
    // 버튼이 한 줄 너비로 늘어나지 않는다.
    expect(
      tester.getSize(find.byKey(const ValueKey('course-tile-add'))).width,
      lessThan(120),
    );
  });

  testWidgets('건물이 둘이면 건물 이름을 붙여 버튼이 둘 나온다', (tester) async {
    final shown = <String>[];
    await _pump(tester, '공다B 410/인102', expanded: true, onShowOnMap: shown.add);

    expect(find.text('공대 다동 강의실 위치 보기'), findsOneWidget);
    expect(find.text('인문학관 강의실 위치 보기'), findsOneWidget);
    await tester.tap(find.text('인문학관 강의실 위치 보기'));
    expect(shown, ['인문학관']);
  });

  testWidgets('접혀 있으면 지도 버튼이 없다', (tester) async {
    await _pump(tester, '공다B 410', expanded: false, onShowOnMap: (_) {});
    expect(find.textContaining('강의실 위치 보기'), findsNothing);
  });

  testWidgets('강의실 글자에서 건물을 못 찾으면 지도 버튼이 없다', (tester) async {
    await _pump(tester, '미정', expanded: true, onShowOnMap: (_) {});
    expect(find.textContaining('강의실 위치 보기'), findsNothing);
  });
}
