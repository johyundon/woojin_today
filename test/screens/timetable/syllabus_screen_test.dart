// 강의계획서 화면: 불러오는 중 → 실제 절 내용, 실패 → 다시 시도,
// 찾을 수 없는 과목 → 안내만(다시 시도 없음)을 확인한다.
import 'dart:io';

import 'package:cp949_codec/cp949_codec.dart';
import 'package:daejin_app/screens/timetable/syllabus_screen.dart';
import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:daejin_app/services/session_cache.dart';
import 'package:daejin_app/services/student_info_service.dart';
import 'package:daejin_app/services/syllabus_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _detail = SyllabusService.parseDetail(
  cp949.decode(
    File('test/services/fixtures/syllabus/syllabus_detail_anonymized.html')
        .readAsBytesSync(),
  ),
);

/// 표로 된 절이 있는 가상 강의계획서.
final _tables = SyllabusService.parseDetail(
  File('test/services/fixtures/syllabus/syllabus_detail_tables.html')
      .readAsStringSync(),
);

/// 호출될 때마다 [results]를 앞에서부터 꺼낸다. Exception이면 던진다.
class _FakeService implements SyllabusServiceBase {
  @override
  Future<Map<String, String>> fetchElectiveAreas({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) async => const {};
  _FakeService(this.results);

  final List<Object> results;
  int calls = 0;
  CourseCatalogItem? lastCourse;

  @override
  Future<SyllabusDetail> fetchSyllabus({
    required CourseCatalogItem course,
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) async {
    lastCourse = course;
    final next = results[calls++];
    if (next is Exception) throw next;
    return next as SyllabusDetail;
  }
}

const _course = CourseCatalogItem(
  seq: 1,
  courseCode: '922601',
  section: '01',
  courseName: 'AI시대의컴퓨팅사고',
  courseType: '교필',
  credit: 2,
  targetGrade: '',
  professor: '김가상',
  rawSchedule: '수11:30-13:30',
  room: '',
  isClosed: false,
  capacity: 0,
  waitlistCount: 0,
  enrollmentRatio: '',
);

Future<void> _pump(
  WidgetTester tester,
  SyllabusServiceBase service, {
  bool withSession = true,
  CourseCatalogItem course = _course,
  StudentInfoServiceBase? studentInfo,
}) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SyllabusScreen(
        course: course,
        year: 2026,
        semester: 2,
        jsessionId: withSession ? 'j' : null,
        wmonid: withSession ? 'w' : null,
        userId2: withSession ? 'u' : null,
        syllabusService: service,
        studentInfoService: studentInfo,
      ),
    ),
  );
}

class _FakeStudentInfo implements StudentInfoServiceBase {
  _FakeStudentInfo(this.department);

  final String? department;

  @override
  Future<StudentInfoResponse> fetchStudentInfo({
    required String userId2,
  }) async => StudentInfoResponse(department: department);
}

/// "과목 추가" 목록에서 고른 전공 과목(개설학과 정보 없음).
const _majorWithoutDepartment = CourseCatalogItem(
  seq: 2,
  courseCode: '252607',
  section: '01',
  courseName: '가상전공과목',
  courseType: '전선',
  credit: 3,
  targetGrade: '3',
  professor: '김가상',
  rawSchedule: '수11:30-13:00',
  room: '',
  isClosed: false,
  capacity: 20,
  waitlistCount: 0,
  enrollmentRatio: '',
);

void main() {
  setUp(SessionCache.clear);

  testWidgets('학과 정보가 없는 전공 과목은 내 학과 전공 목록에서 찾는다', (tester) async {
    final service = _FakeService([_detail]);
    await _pump(
      tester,
      service,
      course: _majorWithoutDepartment,
      studentInfo: _FakeStudentInfo('컴퓨터공학과'),
    );
    await tester.pumpAndSettle();

    // 학생 정보의 "컴퓨터공학과"가 코드표 이름 "컴퓨터공학전공"으로 맞춰진다.
    expect(service.lastCourse?.department, '컴퓨터공학전공');
    expect(find.text('수업의 개요와 유용성'), findsOneWidget);
  });

  testWidgets('내 학과 목록에도 없으면 다른 학과 과목이라고 안내한다', (tester) async {
    await _pump(
      tester,
      _FakeService([
        const SyllabusUnavailableException('강의계획서 목록에 이 과목이 없어요.'),
      ]),
      course: _majorWithoutDepartment,
      studentInfo: _FakeStudentInfo('컴퓨터공학전공'),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('컴퓨터공학전공 전공 목록에 없는 과목이에요.'), findsOneWidget);
    expect(find.text('다시 시도'), findsNothing);
  });

  testWidgets('내 학과를 못 맞추면 과목을 그대로 넘긴다', (tester) async {
    final service = _FakeService([
      const SyllabusUnavailableException('학과 정보가 없어 강의계획서를 찾을 수 없어요.'),
    ]);
    await _pump(
      tester,
      service,
      course: _majorWithoutDepartment,
      studentInfo: _FakeStudentInfo(null),
    );
    await tester.pumpAndSettle();

    expect(service.lastCourse?.department, isNull);
    expect(find.text('학과 정보가 없어 강의계획서를 찾을 수 없어요.'), findsOneWidget);
  });

  testWidgets('불러오면 실제 절 제목·내용과 강의계획서 위쪽 정보를 보여준다', (tester) async {
    await _pump(tester, _FakeService([_detail]));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();

    // 첫 칸은 기본으로 펼쳐져 있다.
    expect(find.text('수업의 개요와 유용성'), findsOneWidget);
    expect(find.textContaining('본 교과목은'), findsOneWidget);
    // 강의계획서 값으로 채운 위쪽 정보. 정원(0)과 연구실은 보여주지 않는다.
    expect(find.text('강의실 가상관 310 강의실'), findsOneWidget);
    expect(find.text('1학년, 2학점'), findsOneWidget);
    expect(find.text('정원'), findsNothing);
    expect(find.text('연구실'), findsNothing);
    expect(find.text('가상관 101 호'), findsNothing);
    // 이 강의계획서에 있는 절 8개가 순서대로 모두 나온다(6·8·9번은 없는 과목).
    for (final title in [
      '선행학습 및 선수과목 요건',
      '핵심역량 및 수업목표',
      '수업형태',
      '수업방법',
      '학습 평가방법',
      '주별 수업계획',
      '연계 비교과 프로그램',
    ]) {
      await tester.scrollUntilVisible(find.text(title), 200);
      expect(find.text(title), findsOneWidget, reason: title);
    }

    await tester.scrollUntilVisible(find.text('학습 평가방법'), -200);
    await tester.tap(find.text('학습 평가방법'));
    await tester.pumpAndSettle();
    expect(find.text('출석'), findsOneWidget);
    expect(find.text('20%'), findsNWidgets(5));
    expect(find.text('학습태도 · 발표'), findsOneWidget);
    // 0% 항목은 빠진다.
    expect(find.textContaining('토의/토론'), findsNothing);
  });

  group('요일별 시간과 강의실', () {
    const rooms = '공다A 414 - VR실습실/공다B 412 - 마이크로컴퓨터실습실';
    Future<void> open(
      WidgetTester tester, {
      required String schedule,
      String room = '',
      String? time,
      String? place,
    }) async {
      await _pump(
        tester,
        _FakeService([
          SyllabusDetail(
            topInfo: [
              if (time != null) (label: '수업시간', value: time),
              if (place != null) (label: '수업장소', value: place),
            ],
            sections: const [],
          ),
        ]),
        course: CourseCatalogItem(
          seq: 1,
          courseCode: '565013',
          section: '01',
          courseName: '마이크로임베디드프로그래밍',
          courseType: '전선',
          credit: 3,
          targetGrade: '3',
          professor: '김가상',
          rawSchedule: schedule,
          room: room,
          isClosed: false,
          capacity: 0,
          waitlistCount: 0,
          enrollmentRatio: '',
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('짝을 알면 요일마다 강의실을 붙인다', (tester) async {
      const time = '월11:30-13:30,수11:30-13:30';
      await open(tester, schedule: time, time: time, place: rooms);
      expect(find.text('월요일'), findsOneWidget);
      expect(find.text('강의실 공다A 414 - VR실습실'), findsOneWidget);
      expect(find.text('수요일'), findsOneWidget);
      expect(find.text('강의실 공다B 412 - 마이크로컴퓨터실습실'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('강의실 공다A 414 - VR실습실')).dy,
        lessThan(tester.getTopLeft(find.text('수요일')).dy),
      );
      expect(find.text('강의실'), findsNothing);
    });

    testWidgets('강의계획서의 요일 순서가 달라도 그 순서로 짝짓는다', (tester) async {
      await open(
        tester,
        schedule: '월11:30-13:30,수11:30-13:30',
        time: '수11:30-13:30,월11:30-13:30',
        place: rooms,
      );
      expect(
        tester.getTopLeft(find.text('강의실 공다B 412 - 마이크로컴퓨터실습실')).dy,
        lessThan(tester.getTopLeft(find.text('수요일')).dy),
      );
    });

    testWidgets('짝을 모르면 강의실만 한 줄씩 적는다', (tester) async {
      const time = '월09:00-10:00,수09:00-10:00,금09:00-10:00';
      await open(tester, schedule: time, room: rooms, time: time, place: rooms);
      expect(find.text('월요일, 수요일, 금요일'), findsOneWidget);
      expect(find.text('강의실'), findsOneWidget);
      expect(
        find.text('공다A 414 - VR실습실\n공다B 412 - 마이크로컴퓨터실습실'),
        findsOneWidget,
      );
    });

    testWidgets('강의계획서에 시간이 없어 순서를 모르면 짝짓지 않는다', (tester) async {
      await open(tester, schedule: '월11:30-13:30,수11:30-13:30', place: rooms);
      expect(find.text('강의실'), findsOneWidget);
      expect(find.textContaining('강의실 공다'), findsNothing);
    });
  });

  testWidgets('표로 된 절은 고른 것과 한 건씩만 보여준다', (tester) async {
    await _pump(tester, _FakeService([_tables]));
    await tester.pumpAndSettle();
    Future<void> open(String title) async {
      await tester.scrollUntilVisible(find.text(title), 200);
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
    }

    await open('수업방법');
    expect(find.text('강의'), findsOneWidget);
    expect(find.text('말로 가르치는 방법'), findsOneWidget);
    expect(find.text('역할극'), findsOneWidget);
    expect(find.text('역할을 맡아 보는 방법'), findsOneWidget);
    await open('수업매체');
    expect(find.text('컴퓨터\n빔프로젝터\n전자칠판\n유인물\n가상 태블릿'), findsOneWidget);
    await open('교재 및 참고자료(독서물 포함)');
    expect(find.text('주교재'), findsOneWidget);
    expect(find.text('가상 자바 프로그래밍'), findsOneWidget);
    expect(find.text('저자'), findsOneWidget); // 저자가 없는 부교재에는 없다.
    await open('과제');
    expect(find.text('기본 과제(중간 과제)'), findsOneWidget);
    expect(find.text('10월 19일'), findsOneWidget);
    await open('주별 수업계획');
    expect(find.text('1주차'), findsOneWidget);
    // 주제와 내용이 같으면 한 번만 나온다.
    expect(find.text('반복문과 배열'), findsOneWidget);
    expect(find.text('필드\n메서드'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('절이 11개를 넘게 와도 11개까지만 보여준다', (tester) async {
    final many = SyllabusDetail(
      topInfo: const [],
      sections: [
        for (var i = 1; i <= 12; i++)
          SyllabusSection(title: '$i. 가상항목$i', bodyText: '내용$i'),
      ],
    );
    await _pump(tester, _FakeService([many]));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('가상항목11'), 200);
    expect(find.text('가상항목11'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('가상항목12'), findsNothing);
  });

  testWidgets('3-1)·3-2)처럼 같은 번호 세부 절은 한 칸으로 합쳐 11번까지 다 보여준다', (tester) async {
    // 실제 강의계획서처럼 1~11번 중 3번만 세부 절 두 개(모두 12절).
    final detail = SyllabusDetail(
      topInfo: const [],
      sections: [
        const SyllabusSection(title: '1. 수업의 개요와 유용성', bodyText: '개요'),
        const SyllabusSection(title: '2. 선행학습 및 선수과목 요건', bodyText: '없음'),
        const SyllabusSection(title: '3-1) 핵심역량 및 수업목표', bodyText: '핵심'),
        const SyllabusSection(title: '3-2) 전공역량 및 수업목표', bodyText: '전공'),
        for (var i = 4; i <= 10; i++)
          SyllabusSection(title: '$i. 가상항목$i', bodyText: '내용$i'),
        const SyllabusSection(title: '11. 연계 비교과 프로그램', bodyText: '없음'),
      ],
    );
    await _pump(tester, _FakeService([detail]));
    await tester.pumpAndSettle();

    expect(find.text('전공역량 및 수업목표'), findsNothing); // 3번 칸 안으로 합침
    await tester.tap(find.text('핵심역량 및 수업목표'));
    await tester.pumpAndSettle();
    expect(find.text('전공역량 및 수업목표'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('연계 비교과 프로그램'), 200);
    expect(find.text('연계 비교과 프로그램'), findsOneWidget);
    expect(find.text('11'), findsOneWidget); // 마지막 칸 번호
  });

  testWidgets('가장 긴 절 제목(17자)도 작은 화면에서 넘치지 않는다', (tester) async {
    const longTitle = '교재 및 참고자료(독서물 포함)';
    expect(longTitle.length, 17);
    final detail = SyllabusDetail(
      topInfo: const [],
      sections: [SyllabusSection(title: '8. $longTitle', bodyText: '가상 교재')],
    );
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SyllabusScreen(
          course: _course,
          year: 2026,
          semester: 2,
          jsessionId: 'j',
          wmonid: 'w',
          userId2: 'u',
          syllabusService: _FakeService([detail]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(longTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('정원이 있는 과목(과목 추가 목록)은 정원을 보여주고 연구실은 보여주지 않는다', (tester) async {
    const withCapacity = CourseCatalogItem(
      seq: 1,
      courseCode: '922601',
      section: '01',
      courseName: 'AI시대의컴퓨팅사고',
      courseType: '교필',
      credit: 2,
      targetGrade: '1',
      professor: '김가상',
      rawSchedule: '수11:30-13:30',
      room: '',
      isClosed: false,
      capacity: 40,
      waitlistCount: 0,
      enrollmentRatio: '30/40',
    );
    await _pump(tester, _FakeService([_detail]), course: withCapacity);
    await tester.pumpAndSettle();

    expect(find.text('정원'), findsOneWidget);
    expect(find.text('40명'), findsOneWidget);
    expect(find.text('연구실'), findsNothing);
    expect(find.text('가상관 101 호'), findsNothing);
  });

  testWidgets('실패하면 안내와 다시 시도, 다시 시도가 성공하면 내용이 나온다', (tester) async {
    final service = _FakeService([
      const SyllabusNetworkException('끊김'),
      _detail,
    ]);
    await _pump(tester, service);
    await tester.pumpAndSettle();

    expect(find.text('강의계획서를 불러오지 못했어요.'), findsOneWidget);
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();

    expect(service.calls, 2);
    expect(find.text('수업의 개요와 유용성'), findsOneWidget);
  });

  testWidgets('찾을 수 없는 과목은 안내만 하고 다시 시도는 없다', (tester) async {
    await _pump(
      tester,
      _FakeService([
        const SyllabusUnavailableException('이 과목은 강의계획서를 찾을 수 없어요.'),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('이 과목은 강의계획서를 찾을 수 없어요.'), findsOneWidget);
    expect(find.text('다시 시도'), findsNothing);
  });

  testWidgets('로그인 정보가 없으면 요청하지 않고 안내한다', (tester) async {
    final service = _FakeService([]);
    await _pump(tester, service, withSession: false);
    await tester.pumpAndSettle();

    expect(service.calls, 0);
    expect(find.text('로그인 정보가 없어 강의계획서를 불러올 수 없어요.'), findsOneWidget);
  });
}
