// "시간표 만들기" 시트에서 펼친 과목 칸에 강의실 건물 "지도에서 보기"가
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
  testWidgets('펼친 과목 칸에 건물마다 지도에서 보기가 나오고 누르면 건물을 알려 준다', (tester) async {
    final shown = <String>[];
    await _pump(tester, '공다B 410/인102', expanded: true, onShowOnMap: shown.add);

    expect(find.text('공대 다동 지도에서 보기'), findsOneWidget);
    expect(find.text('인문학관 지도에서 보기'), findsOneWidget);
    await tester.tap(find.text('공대 다동 지도에서 보기'));
    expect(shown, ['공대 다동']);
  });

  testWidgets('접혀 있으면 지도 버튼이 없다', (tester) async {
    await _pump(tester, '공다B 410', expanded: false, onShowOnMap: (_) {});
    expect(find.textContaining('지도에서 보기'), findsNothing);
  });

  testWidgets('강의실 글자에서 건물을 못 찾으면 지도 버튼이 없다', (tester) async {
    await _pump(tester, '미정', expanded: true, onShowOnMap: (_) {});
    expect(find.textContaining('지도에서 보기'), findsNothing);
  });
}
