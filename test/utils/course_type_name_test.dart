import 'dart:convert';
import 'dart:io';

import 'package:daejin_app/utils/course_type_name.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('이수구분 줄임말을 풀어 쓰고, 확인하지 못한 말은 그대로 둔다', () {
    expect(courseTypeName('전필'), '전공필수');
    expect(courseTypeName(' 전선 '), '전공선택');
    expect(courseTypeName('교필'), '교양필수');
    expect(courseTypeName('교선'), '교양선택');
    expect(courseTypeName('교선4균형'), '교양선택 4균형');
    expect(courseTypeName('전공선택'), '전공선택');
    for (final same in ['전기', '일선', '교직', '', '2021-1']) {
      expect(courseTypeName(same), same);
    }
  });

  test('실제 2026-2 개설과목에서 줄임말로 남는 것은 전기, 일선뿐이다', () {
    final json = jsonDecode(
      File('test/screens/timetable/fixtures/ai_catalog_2026_2.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final left = {
      for (final r in json['all'] as List)
        courseTypeName(r['courseType'] as String),
    }.where((name) => name.length < 4);
    expect(left.toSet(), {'전기', '일선', '교직'});
  });
}
