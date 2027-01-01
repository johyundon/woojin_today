// 과목 상세 팝업의 강의실 줄 아래 "지도에서 보기"가 강의실 건물마다 한 번씩
// 나오고, 누르면 그 건물 이름을 알려 주는지 확인한다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:daejin_app/screens/timetable/widgets/course_detail_dialog.dart';
import 'package:daejin_app/services/course_catalog_service.dart';

CourseCatalogItem _course(String room) => CourseCatalogItem(
  seq: 1,
  courseCode: '123456',
  section: '01',
  courseName: '자료구조',
  courseType: '전필',
  credit: 3,
  targetGrade: '2',
  professor: '교수',
  rawSchedule: '월09:00-10:15,수09:00-10:15',
  room: room,
  isClosed: false,
  capacity: 40,
  waitlistCount: 0,
  enrollmentRatio: '0',
);

Future<void> _pump(
  WidgetTester tester,
  String room, {
  ValueChanged<String>? onShowOnMap,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: CourseDetailDialog(
        course: _course(room),
        onViewSyllabus: () {},
        onShowOnMap: onShowOnMap,
      ),
    ),
  ),
);

void main() {
  test('강의실 글자에서 건물을 찾고 같은 건물은 한 번만', () {
    expect(CourseDetailDialog.buildingsForRooms('공다A 410/인102'), [
      '공대 다동',
      '인문학관',
    ]);
    expect(CourseDetailDialog.buildingsForRooms('인102/인304'), ['인문학관']);
    expect(CourseDetailDialog.buildingsForRooms('미정'), isEmpty);
  });

  test('강의실 글자에서 고른 건물의 강의실 번호만 찾는다', () {
    expect(CourseDetailDialog.roomCodesInBuilding('공다A 410/인102', '인문학관'), {
      '인102',
    });
    expect(CourseDetailDialog.roomCodesInBuilding('인102 / 인316호', '인문학관'), {
      '인102',
      '인316',
    });
    // 강의실 표에 없는 번호는 건물만 찾고 강조는 하지 않는다.
    expect(CourseDetailDialog.roomCodesInBuilding('인999', '인문학관'), isEmpty);
    // 실제 시간표 표기(번호 - 이름).
    expect(
      CourseDetailDialog.roomCodesInBuilding(
        '공다A 414 - VR실습실/공다B 412 - 마이크로컴퓨터실습실',
        '공대 다동',
      ),
      {'공다A 414', '공다B 412'},
    );
  });

  testWidgets('건물마다 지도에서 보기가 나오고 누르면 건물 이름을 알려 준다', (tester) async {
    final shown = <String>[];
    await _pump(tester, '공다A 410/인102', onShowOnMap: shown.add);

    expect(find.text('공대 다동 지도에서 보기'), findsOneWidget);
    expect(find.text('인문학관 지도에서 보기'), findsOneWidget);
    await tester.tap(find.text('인문학관 지도에서 보기'));
    expect(shown, ['인문학관']);
  });

  testWidgets('건물을 모르는 강의실이거나 콜백이 없으면 버튼이 없다', (tester) async {
    await _pump(tester, '미정', onShowOnMap: (_) {});
    expect(find.textContaining('지도에서 보기'), findsNothing);

    await _pump(tester, '인102');
    expect(find.textContaining('지도에서 보기'), findsNothing);
  });

  testWidgets('요일과 강의실의 짝을 모르면 강의실만 한 줄씩 적는다', (tester) async {
    await _pump(tester, '인102/인304');
    expect(find.text('강의실 인102'), findsOneWidget);
    expect(find.text('강의실 인304'), findsOneWidget);

    await _pump(tester, '인102/인304/인305');
    expect(find.text('월요일, 수요일'), findsOneWidget);
    expect(find.text('강의실'), findsOneWidget);
    for (final room in ['인102', '인304', '인305']) {
      expect(find.text(room), findsOneWidget);
    }
  });
}
