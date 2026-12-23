// 학사일정으로 방학·계절학기를 가리는 규칙과, 저장해 둔 학사일정·빈 계절학기
// 시간표를 다시 써서 학교에 되묻지 않는지 확인한다.

import 'dart:convert';

import 'package:daejin_app/services/academic_schedule_service.dart';
import 'package:daejin_app/services/my_timetable_service.dart';
import 'package:daejin_app/utils/school_break.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

AcademicScheduleItem _item(String title, DateTime start, DateTime end) =>
    AcademicScheduleItem(start: start, end: end, title: title);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final items = [
    _item('겨울방학', DateTime(2026, 12, 21), DateTime(2027, 2, 28)),
    _item('겨울 계절학기', DateTime(2026, 12, 21), DateTime(2027, 1, 12)),
    _item('겨울 계절학기 성적 입력', DateTime(2027, 1, 12), DateTime(2027, 1, 14)),
  ];

  test('첫날·마지막 날을 포함하고, 겹치면 계절학기가 먼저다', () {
    expect(schoolBreakOn(items, DateTime(2026, 12, 20, 23)), isNull);
    expect(
      schoolBreakOn(items, DateTime(2026, 12, 21))!.kind,
      SchoolBreakKind.seasonal,
    );
    expect(
      schoolBreakOn(items, DateTime(2027, 1, 12, 23))!.kind,
      SchoolBreakKind.seasonal,
    );
    expect(
      schoolBreakOn(items, DateTime(2027, 1, 13))!.kind,
      SchoolBreakKind.vacation,
    );
    expect(
      schoolBreakOn(items, DateTime(2027, 2, 28, 23))!.kind,
      SchoolBreakKind.vacation,
    );
    expect(schoolBreakOn(items, DateTime(2027, 3, 1)), isNull);
  });

  test('저장한 지 하루가 지난 학사일정도 readSaved로 읽는다', () async {
    SharedPreferences.setMockInitialValues({
      'academic_schedule_2026_12': jsonEncode({
        'savedAt': '2026-10-31T00:00:00.000',
        'items': [items.first.toJson()],
      }),
    });

    final saved = await AcademicScheduleService.readSaved(2026, 12);
    expect(saved!.single.title, '겨울방학');
    expect(await AcademicScheduleService.readSaved(2027, 1), isNull);
  });

  for (final (semester, requests) in [(22, 1), (2, 2)]) {
    test('과목이 없는 $semester 학기는 두 번 열 때 $requests번 묻는다', () async {
      final bodies = <String>[];
      for (var i = 0; i < 2; i++) {
        await MyTimetableService(
          client: MockClient((request) async {
            bodies.add(request.body);
            return http.Response('<table id="tTbl"></table>', 200);
          }),
        ).fetchMyTimetable(
          year: 2026,
          semester: semester,
          jsessionId: 'j',
          wmonid: 'w',
          userId2: 'u',
        );
      }
      expect(bodies, List.filled(requests, 'selectYear=2026$semester'));
    });
  }
}
