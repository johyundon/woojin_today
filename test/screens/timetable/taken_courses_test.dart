// 이미 들은 과목은 시간표에 담지 못하게 막는지 확인한다.
import 'package:daejin_app/screens/graduation/models/graduation_credit.dart';
import 'package:daejin_app/screens/timetable/models/saved_timetable.dart';
import 'package:daejin_app/screens/timetable/services/saved_timetable_storage.dart';
import 'package:daejin_app/screens/timetable/services/taken_courses.dart';
import 'package:daejin_app/screens/timetable/timetable_screen.dart';
import 'package:daejin_app/screens/timetable/widgets/course_block.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:daejin_app/services/graduation_credit_service.dart';
import 'package:daejin_app/services/my_timetable_service.dart';
import 'package:daejin_app/services/session_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CourseCatalogItem _item(
  String code,
  String name, {
  String schedule = '월10:00-11:15',
}) => CourseCatalogItem(
  seq: 1,
  courseCode: code,
  section: '01',
  courseName: name,
  courseType: '전선',
  credit: 3,
  targetGrade: '1',
  professor: '김가상',
  rawSchedule: schedule,
  room: '가상관 101',
  isClosed: false,
  capacity: 0,
  waitlistCount: 0,
  enrollmentRatio: '',
);

GraduationCourseRecord _record(
  String semester,
  String grade, {
  String code = '900001',
  String name = '가상과목',
}) => GraduationCourseRecord(
  name: name,
  code: code,
  semester: semester,
  credit: 3,
  grade: grade,
);

GraduationCreditSummary _summary(List<GraduationCourseRecord> courses) =>
    GraduationCreditSummary(
      categories: [
        GraduationCreditCategory(label: '전선', earned: 3, courses: courses),
      ],
      fetchedAt: DateTime(2026),
    );

class _Storage implements SavedTimetableStorage {
  @override
  Future<List<SavedTimetable>> loadAll() async => [];

  @override
  Future<SavedTimetable?> loadPreferred({
    required int year,
    required int semester,
  }) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Credit implements GraduationCreditServiceBase {
  _Credit(this.courses);

  /// null이면 자료를 못 받은 것으로 한다.
  final List<GraduationCourseRecord>? courses;

  @override
  Future<GraduationCreditSummary> fetchSummary({
    required String userId2,
    bool forceRefresh = false,
  }) async => courses == null
      ? throw const GraduationCreditNetworkException('끊김')
      : _summary(courses!);
}

class _Catalog implements CourseCatalogServiceBase {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value([
    _item('900001', '가상과목'),
    _item('900002', '다른과목', schedule: '화10:00-11:15'),
  ]);
}

class _Mine implements MyTimetableServiceBase {
  _Mine(this.courses);
  final List<CourseCatalogItem> courses;

  @override
  Future<MyTimetableResponse> fetchMyTimetable({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) async => MyTimetableResponse(courses: courses);
}

const _mine = CourseCatalogItem(
  seq: 1,
  courseCode: '900001',
  section: '02',
  courseName: '가상과목',
  courseType: '전선',
  credit: 3,
  targetGrade: '',
  professor: '김가상',
  rawSchedule: '목10:00-11:15',
  room: '가상관 101',
  isClosed: false,
  capacity: 0,
  waitlistCount: 0,
  enrollmentRatio: '',
);

Future<void> _open(
  WidgetTester tester, {
  List<GraduationCourseRecord>? taken,
  List<CourseCatalogItem> mine = const [],
}) async {
  tester.view.physicalSize = const Size(780, 2800);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: TimetableScreen(
        jsessionId: 'j',
        wmonid: 'w',
        userId2: 'u',
        courseCatalogService: _Catalog(),
        myTimetableService: _Mine(mine),
        savedTimetableStorage: _Storage(),
        graduationCreditService: _Credit(taken),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(ValueKey(mine.isEmpty ? 'timetable-create' : 'timetable-edit')),
  );
  await tester.pumpAndSettle();
}

Future<void> _expand(WidgetTester tester, String name) async {
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

void main() {
  setUp(SessionCache.clear);

  group('TakenCourses', () {
    GraduationCourseRecord? find(
      List<GraduationCourseRecord> records, {
      String code = '900001',
      String name = '가상과목',
      int year = 2026,
      int semester = 2,
    }) =>
        TakenCourses.fromSummary(_summary(records))
            .find(_item(code, name), year: year, semester: semester);

    test('앞선 학기에 학점을 받은 과목을 찾는다', () {
      for (final grade in ['A+', 'B', 'C+', 'D0', 'P']) {
        expect(find([_record('2026-1', grade)]), isNotNull, reason: grade);
      }
    });

    test('F이거나 성적이 아직 없으면 막지 않는다', () {
      for (final grade in ['F', '', 'NP', '?']) {
        expect(find([_record('2026-1', grade)]), isNull, reason: grade);
      }
    });

    test('보고 있는 학기와 그 뒤에 들은 과목은 막지 않는다', () {
      expect(find([_record('2026-2', 'A')]), isNull);
      expect(find([_record('2026-2', 'A')], year: 2025), isNull);
      expect(
        find([_record('2026-2', 'A')], year: 2027, semester: 1),
        isNotNull,
      );
      expect(find([_record('2026-여름', 'A')]), isNull);
      expect(find([_record('2025-여름', 'A')]), isNotNull);
    });

    test('여러 번 듣는 과목은 막지 않는다', () {
      expect(find([_record('2026-1', 'P')], name: '채플1'), isNull);
      expect(find([_record('2025-2', 'P'), _record('2026-1', 'P')]), isNull);
    });

    test('과목코드로 비교하고, 코드가 없는 예전 자료만 과목명으로 비교한다', () {
      expect(find([_record('2026-1', 'A')], code: '900009'), isNull);
      expect(
        find([_record('2026-1', 'A', code: '', name: '가상 과목')], code: '900009'),
        isNotNull,
      );
    });
  });

  test('자동 생성 후보에서 들은 과목을 뺀다', () {
    final catalog = [
      _item('900001', '가상과목'),
      _item('900002', '다른과목', schedule: '화10:00-11:15'),
    ];
    final left = TakenCourses.fromSummary(_summary([_record('2024-1', 'A')]))
        .without(catalog, year: 2026, semester: 2);
    expect(left.map((c) => c.courseCode), ['900002']);
    expect(
      TakenCourses.none.without(catalog, year: 2026, semester: 2),
      hasLength(2),
    );
  });

  group('시간표 만들기', () {
    testWidgets('들은 과목은 이유를 보여 주고 담기지 않는다', (tester) async {
      await _open(tester, taken: [_record('2024-1', 'B+')]);
      expect(find.text('이미 들은 과목'), findsOneWidget);

      await _expand(tester, '가상과목');
      expect(find.text('2024년 1학기에 들은 과목이라 담을 수 없어요.'), findsOneWidget);
      expect(find.byType(CourseSlotPreview), findsNothing);
      expect(find.text('담기'), findsNothing);
      expect(find.text('강의계획서'), findsOneWidget);

      await _expand(tester, '다른과목');
      await tester.tap(find.text('담기'));
      await tester.pumpAndSettle();
      expect(find.byType(CourseBlock), findsWidgets);
    });

    testWidgets('성적 자료를 못 받으면 담을 수 있다', (tester) async {
      await _open(tester);
      await _expand(tester, '가상과목');
      expect(find.text('이미 들은 과목'), findsNothing);
      expect(find.text('담기'), findsOneWidget);
    });

    testWidgets('이미 내 시간표에 있는 과목은 다른 분반으로 바꿀 수 있다', (tester) async {
      await _open(tester, taken: [_record('2024-1', 'C')], mine: [_mine]);
      expect(find.text('이미 들은 과목'), findsNothing);
      await _expand(tester, '가상과목');
      expect(find.text('담기'), findsOneWidget);
    });
  });
}
