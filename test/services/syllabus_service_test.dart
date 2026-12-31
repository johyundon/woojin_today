// 강의계획서 서비스: 분류 고르기 → 목록에서 상세 링크 찾기 → 상세 읽기를
// 익명 fixture로 검증한다. 상세 fixture는 Notion 명세의 실제 응답 예시에서
// 교수 이름·연락처·연구실·강의실·교수번호를 가짜 값으로 바꾸고, 읽지 않는
// 표(수업방법)와 일부 주차를 줄인 것이다(EUC-KR 저장).
import 'dart:convert';
import 'dart:io';

import 'package:daejin_app/services/course_catalog_service.dart';
import 'package:daejin_app/services/syllabus_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _dir = 'test/services/fixtures/syllabus';

CourseCatalogItem _course({
  String code = '922601',
  String section = '01',
  String type = '교필',
  String? department,
}) => CourseCatalogItem(
  seq: 1,
  courseCode: code,
  section: section,
  courseName: 'AI시대의컴퓨팅사고',
  courseType: type,
  credit: 2,
  targetGrade: '',
  professor: '김가상',
  rawSchedule: '수11:30-13:30',
  room: '',
  isClosed: false,
  capacity: 0,
  waitlistCount: 0,
  enrollmentRatio: '',
  department: department,
);

http.Response _euckr(String file) => http.Response.bytes(
  File('$_dir/$file').readAsBytesSync(),
  200,
  headers: {'content-type': 'text/html; charset=euc-kr'},
);

void main() {
  setUp(() {
    SyllabusService.clearCache();
    SharedPreferences.setMockInitialValues({});
  });

  group('분류 고르기(categoryQuery)', () {
    test('교필/교직/일선은 고정 코드', () {
      expect(
        SyllabusService.categoryQuery(_course(type: '교필')),
        'ic_kwa=B41001',
      );
      expect(
        SyllabusService.categoryQuery(_course(type: '교직')),
        'ic_kwa=B41004',
      );
      expect(
        SyllabusService.categoryQuery(_course(type: '일선')),
        'ic_kwa=B41020',
      );
    });

    test('전공은 개설학과 이름을 학과 코드로 바꾼다(뒤 공백 포함)', () {
      expect(
        SyllabusService.categoryQuery(
          _course(type: '전필', department: '컴퓨터공학전공'),
        ),
        'ic_kwa=B41005&ic_kwa_1=AA0194%20',
      );
      expect(
        SyllabusService.categoryQuery(
          _course(type: '전선', department: 'AI빅데이터전공'),
        ),
        'ic_kwa=B41005&ic_kwa_1=AA0816%20',
      );
    });

    test('교양선택, 모르는 학과, 학과 없는 전공은 null', () {
      expect(SyllabusService.categoryQuery(_course(type: '교선')), isNull);
      expect(
        SyllabusService.categoryQuery(_course(type: '전필', department: '없는학과')),
        isNull,
      );
      expect(SyllabusService.categoryQuery(_course(type: '전필')), isNull);
    });
  });

  test('찾을 수 없는 이유를 과목 상태별로 알려준다', () {
    expect(
      SyllabusService.unavailableReason(_course(type: '전필')),
      contains('내 시간표 불러오기'),
    );
    expect(
      SyllabusService.unavailableReason(
        _course(type: '전필', department: '없는학과'),
      ),
      '없는학과의 강의계획서 목록을 찾을 수 없어요.',
    );
  });

  test('목록에서 링크 주소의 과목코드-분반으로 상세 링크를 찾는다', () {
    final bytes = File('$_dir/syllabus_list_anonymized.html').readAsBytesSync();
    final html = String.fromCharCodes(bytes); // 링크 주소는 ASCII라 충분.
    final links = SyllabusService.parseList(html);

    expect(links.keys, {'922601-01', '922601-02', '927381-21'});
    expect(
      links['922601-02'],
      'Blsn020303.jsp?fhd_00=922601&fhd_01=02&fhd_02=2026&fhd_03=2&fhd_04=7654321',
    );
  });

  group('fetchSyllabus', () {
    test('목록 1번 → 상세 1번을 부르고, 상세 주소에 교수번호가 들어간다', () async {
      final requested = <Uri>[];
      final service = SyllabusService(
        client: MockClient((request) async {
          requested.add(request.url);
          return request.url.path.endsWith('Blsn020302.jsp')
              ? _euckr('syllabus_list_anonymized.html')
              : _euckr('syllabus_detail_anonymized.html');
        }),
      );

      final detail = await service.fetchSyllabus(
        course: _course(),
        year: 2026,
        semester: 2,
        jsessionId: 'J',
        wmonid: 'W',
        userId2: 'U',
      );

      expect(requested, hasLength(2));
      expect(
        requested[0].toString(),
        'https://dreams2.daejin.ac.kr/sugang/center/Blsn020302.jsp'
        '?fhd_yyyy=2026&fhd_shtm=2&ic_kwa=B41001',
      );
      expect(
        requested[1].toString(),
        'https://dreams2.daejin.ac.kr/sugang/center/Blsn020303.jsp'
        '?fhd_00=922601&fhd_01=01&fhd_02=2026&fhd_03=2&fhd_04=1234567',
      );
      expect(detail.info('담당교수'), '김가상');
    });

    test('같은 학기·분류 목록과 같은 상세는 다시 요청하지 않는다', () async {
      var calls = 0;
      final service = SyllabusService(
        client: MockClient((request) async {
          calls++;
          return request.url.path.endsWith('Blsn020302.jsp')
              ? _euckr('syllabus_list_anonymized.html')
              : _euckr('syllabus_detail_anonymized.html');
        }),
      );
      Future<void> open(String section) => service.fetchSyllabus(
        course: _course(section: section),
        year: 2026,
        semester: 2,
        jsessionId: 'J',
        wmonid: 'W',
        userId2: 'U',
      );

      await open('01');
      await open('01');
      await open('02');

      expect(calls, 3); // 목록 1 + 상세(01) 1 + 상세(02) 1
    });

    test('교양선택은 영역 목록을 앞에서부터 찾다가 있으면 멈추고 상세를 연다', () async {
      // 제1·2영역은 비어 있고 제3영역 목록에 과목이 있는 서버.
      final requested = <Uri>[];
      final service = SyllabusService(
        client: MockClient((request) async {
          requested.add(request.url);
          if (!request.url.path.endsWith('Blsn020302.jsp')) {
            return _euckr('syllabus_detail_anonymized.html');
          }
          return request.url.query.contains('B42003')
              ? _euckr('syllabus_list_anonymized.html')
              : http.Response('<html><body><table></table></body></html>', 200);
        }),
      );
      Future<SyllabusDetail> open() => service.fetchSyllabus(
        course: _course(type: '교선'),
        year: 2026,
        semester: 2,
        jsessionId: 'J',
        wmonid: 'W',
        userId2: 'U',
      );

      final detail = await open();
      expect(requested.map((u) => u.query), [
        'fhd_yyyy=2026&fhd_shtm=2&ic_kwa=B41002&ic_kwa_2=B42001%20',
        'fhd_yyyy=2026&fhd_shtm=2&ic_kwa=B41002&ic_kwa_2=B42002%20',
        'fhd_yyyy=2026&fhd_shtm=2&ic_kwa=B41002&ic_kwa_2=B42003%20',
        'fhd_00=922601&fhd_01=01&fhd_02=2026&fhd_03=2&fhd_04=1234567',
      ]);
      expect(detail.info('담당교수'), '김가상');

      // 다시 열면 받은 목록과 상세를 그대로 쓴다.
      await open();
      expect(requested, hasLength(4));
    });

    test('교양선택 영역 12개 어디에도 없으면 Unavailable', () async {
      var calls = 0;
      final service = SyllabusService(
        client: MockClient((request) async {
          calls++;
          return http.Response(
            '<html><body><table></table></body></html>',
            200,
          );
        }),
      );

      await expectLater(
        service.fetchSyllabus(
          course: _course(type: '교선'),
          year: 2026,
          semester: 2,
          jsessionId: 'J',
          wmonid: 'W',
          userId2: 'U',
        ),
        throwsA(
          isA<SyllabusUnavailableException>().having(
            (e) => e.message,
            'message',
            '교양선택 영역 목록에서 이 과목을 찾지 못했어요.',
          ),
        ),
      );
      expect(calls, 12);
    });

    test('목록에 과목이 없으면 Unavailable', () async {
      final service = SyllabusService(
        client: MockClient(
          (request) async => _euckr('syllabus_list_anonymized.html'),
        ),
      );

      await expectLater(
        service.fetchSyllabus(
          course: _course(code: '999999'),
          year: 2026,
          semester: 2,
          jsessionId: 'J',
          wmonid: 'W',
          userId2: 'U',
        ),
        throwsA(isA<SyllabusUnavailableException>()),
      );
    });

    test('서버 오류와 네트워크 오류를 구분한다', () async {
      Future<void> run(MockClient client) => SyllabusService(client: client)
          .fetchSyllabus(
            course: _course(),
            year: 2026,
            semester: 2,
            jsessionId: 'J',
            wmonid: 'W',
            userId2: 'U',
          );

      await expectLater(
        run(MockClient((_) async => http.Response('err', 500))),
        throwsA(isA<SyllabusServerException>()),
      );
      await expectLater(
        run(MockClient((_) async => throw Exception('끊김'))),
        throwsA(isA<SyllabusNetworkException>()),
      );
    });
  });

  group('분류 목록에 없을 때 개설학과 전공 목록에서 다시 찾기', () {
    // 일선 목록(B41020)은 비어 있고, 학과 전공 목록에 과목이 있는 서버.
    MockClient server(List<Uri> requested) => MockClient((request) async {
      requested.add(request.url);
      if (!request.url.path.endsWith('Blsn020302.jsp')) {
        return _euckr('syllabus_detail_anonymized.html');
      }
      return request.url.query.contains('B41020')
          ? http.Response('<html><body><table></table></body></html>', 200)
          : _euckr('syllabus_list_anonymized.html');
    });

    Future<SyllabusDetail> open(SyllabusService service, {String? dept}) =>
        service.fetchSyllabus(
          course: _course(type: '일선', department: dept),
          year: 2026,
          semester: 2,
          jsessionId: 'J',
          wmonid: 'W',
          userId2: 'U',
        );

    test('일선 목록에 없으면 개설학과 목록을 한 번 더 부르고 상세를 연다', () async {
      final requested = <Uri>[];
      final detail = await open(
        SyllabusService(client: server(requested)),
        dept: 'AI빅데이터전공',
      );

      expect(requested.map((u) => u.query), [
        'fhd_yyyy=2026&fhd_shtm=2&ic_kwa=B41020',
        'fhd_yyyy=2026&fhd_shtm=2&ic_kwa=B41005&ic_kwa_1=AA0816%20',
        'fhd_00=922601&fhd_01=01&fhd_02=2026&fhd_03=2&fhd_04=1234567',
      ]);
      expect(detail.info('담당교수'), '김가상');
    });

    test('다시 열면 두 목록과 상세 모두 저장된 것을 쓴다', () async {
      final requested = <Uri>[];
      final service = SyllabusService(client: server(requested));
      await open(service, dept: 'AI빅데이터전공');
      await open(service, dept: 'AI빅데이터전공');

      expect(requested, hasLength(3));
    });

    test('개설학과를 모르면 분류 목록만 보고 Unavailable', () async {
      final requested = <Uri>[];
      await expectLater(
        open(SyllabusService(client: server(requested))),
        throwsA(isA<SyllabusUnavailableException>()),
      );
      expect(requested, hasLength(1));
    });
  });

  group('상세 읽기(parseDetail)', () {
    late SyllabusDetail detail;
    setUpAll(() async {
      final service = SyllabusService(
        client: MockClient(
          (request) async => request.url.path.endsWith('Blsn020302.jsp')
              ? _euckr('syllabus_list_anonymized.html')
              : _euckr('syllabus_detail_anonymized.html'),
        ),
      );
      SyllabusService.clearCache();
      detail = await service.fetchSyllabus(
        course: _course(),
        year: 2026,
        semester: 2,
        jsessionId: 'J',
        wmonid: 'W',
        userId2: 'U',
      );
    });

    test('상단 정보: 첫 table1의 라벨-값 쌍(줄바꿈은 공백으로)', () {
      expect(detail.info('교과목명(국문)'), 'AI시대의컴퓨팅사고');
      expect(detail.info('교과번호-분반'), '922601-01');
      expect(detail.info('수업장소'), '가상관 310 강의실');
      expect(detail.info('수강대상'), '1학년');
      expect(detail.info('학점/강의/실습'), '2/4/0');
      expect(detail.info('연구실'), '가상관 101 호');
    });

    test('번호 매겨진 절 제목을 순서대로 읽는다', () {
      expect(detail.sections.map((s) => s.title), [
        '1. 수업의 개요와 유용성',
        '2. 선행학습 및 선수과목 요건',
        '3-1) 핵심역량 및 수업목표',
        '4. 수업형태',
        '5. 수업방법',
        '7. 학습 평가방법',
        '10. 주별 수업계획',
        '11. 연계 비교과 프로그램',
      ]);
      expect(detail.section('2.')!.bodyText, '해당사항 없음');
      expect(detail.section('1.')!.bodyText, startsWith('본 교과목은'));
    });

    test('핵심역량: %가 있는 행만(6대 역량 정의 표는 제외)', () {
      expect(detail.section('3-1)')!.competencies, [
        (
          name: '창의융합역량',
          ratio: '70%(주역량)',
          goal: 'AI 기술을 활용해 다양한 정보를 효과적으로 처리하고 창의적으로 문제를 해결하는 역량을 함양',
        ),
        (
          name: '혁신역량',
          ratio: '30%(부역량)',
          goal: '주어진 문제를 해결하는 과정을 통해 도전과 비판적 사고력을 함양',
        ),
      ]);
    });

    test('평가방법: rowspan 묶음 이름을 이어받는다', () {
      final evaluations = detail.section('7.')!.evaluations!;
      expect(evaluations.map((e) => '${e.name}=${e.ratio}'), [
        '출석=20%',
        '중간시험=20%',
        '기말시험=20%',
        '과제=20%',
        '학습태도 (루브릭평가 포함) · 발표=20%',
        '학습태도 (루브릭평가 포함) · 토의/토론=0%',
        '학습태도 (루브릭평가 포함) · 팀활동 참여도=0%',
        '학습태도 (루브릭평가 포함) · 수시시험=0%',
        '학습태도 (루브릭평가 포함) · 실무현장평가=0%',
        '기타=0%',
      ]);
    });

    test('주별 수업계획: 주차·주제·내용(줄바꿈 유지)·방법', () {
      final weeks = detail.section('10.')!.weeks!;
      expect(weeks.map((w) => w.week), ['1', '2', '8', '15']);
      expect(weeks.first.topic, '강의 소개');
      expect(weeks.first.content, '■ 수업 개요 및 학습 목표 소개\n■ AI 개념과 발전 과정 소개');
      expect(weeks.first.method, '강의,실습');
    });

    test('고르는 표는 ●가 있는 것만 읽는다', () {
      expect(detail.section('4.')!.bodyText, '이론수업\n강의실수업');
      expect(
        detail.section('5.')!.bodyText,
        '강의(lecture)\n교수자가 학습자들에게 다양한 언어적, 비언어적 수단을 통해 '
        '가르칠 내용을 전달하는 방법',
      );
    });

    group('표 모양이 다른 가상 강의계획서', () {
      final tables = SyllabusService.parseDetail(
        File('$_dir/syllabus_detail_tables.html').readAsStringSync(),
      );
      String body(String prefix) => tables.section(prefix)!.bodyText;

      test('본문에 굵게 쓴 번호는 절 제목이 아니고, 문단마다 줄이 나뉜다', () {
        expect(tables.sections.map((s) => s.title.split('.').first), [
          '1', '3-2) 전공역량 및 수업목표', '4', '5', '6', '7', '8', '9', '10', //
        ]);
        expect(body('1.'), '1. 이 과목은\n자바의 기초를 배운다.\n2. 준비물\n• 노트북');
      });

      test('전공역량 이름 끝의 %는 뺀다', () {
        expect(tables.section('3-2)')!.competencies!.single.name, '가상개발');
      });

      test('수업형태·수업방법·수업매체는 고른 것만', () {
        expect(body('4.'), '이론수업+실습\n강의실수업');
        expect(body('5.'), '강의(lecture)\n말로 가르치는 방법\n역할극\n역할을 맡아 보는 방법');
        expect(body('6.'), '컴퓨터\n빔프로젝터\n전자칠판\n유인물\n가상 태블릿');
      });

      test('교재와 과제는 한 건씩 묶고 번호와 빈칸은 뺀다', () {
        expect(
          body('8.'),
          '주교재 · 가상 자바 프로그래밍 · 김가상 · 가상출판 · 2025\n\n'
          '부교재 · 가상 자바 문제집',
        );
        expect(
          body('9.'),
          '기본 과제(중간 과제) · 리포트 온라인 제출\n'
          '제출일자: 10월 19일\n피드백일자: 10월 26일\n\n'
          '심화 과제 · 리포트 온라인 제출\n'
          '제출일자: 9월 1일\n피드백일자: 9월 1일',
        );
      });

      test('교재와 과제를 칸 이름과 함께 한 건씩 읽는다', () {
        expect(tables.section('8.')!.records!.first, [
          (label: '구분', value: '주교재'),
          (label: '교재명', value: '가상 자바 프로그래밍'),
          (label: '저자', value: '김가상'),
          (label: '출판사', value: '가상출판'),
          (label: '출판년도', value: '2025'),
        ]);
        final homework = tables.section('9.')!.records!;
        expect(homework, hasLength(2));
        expect(homework.last.last, (label: '피드백일자', value: '9월 1일'));
      });

      test('평가 비율과 주차를 다르게 적어도 읽는다', () {
        expect(
          tables.section('7.')!.evaluations!.map((e) => '${e.name}=${e.ratio}'),
          ['출석=30%', '과제=70%'],
        );
        final weeks = tables.section('10.')!.weeks!;
        expect(weeks.map((w) => w.week), ['1', '2~3', '5']);
        expect(weeks[1].content, '클래스\n필드\n메서드');
        // 학교 자료에 두 번 적힌 말은 한 번만 남긴다.
        expect(weeks.last.content, '오버라이딩 / 다형성');
      });
    });

    test('읽을 수 없는 글자가 섞여도 나머지 글은 깨지지 않는다', () async {
      final bytes = File('$_dir/syllabus_detail_anonymized.html')
          .readAsBytesSync()
          .toList();
      final at = bytes.length - 40;
      bytes.insertAll(at, [0x80, 0x20]);
      final service = SyllabusService(
        client: MockClient(
          (request) async => request.url.path.endsWith('Blsn020302.jsp')
              ? _euckr('syllabus_list_anonymized.html')
              : http.Response.bytes(bytes, 200),
        ),
      );
      SyllabusService.clearCache();
      SharedPreferences.setMockInitialValues({});
      final broken = await service.fetchSyllabus(
        course: _course(),
        year: 2026,
        semester: 2,
        jsessionId: 'J',
        wmonid: 'W',
        userId2: 'U',
      );
      expect(broken.info('담당교수'), '김가상');
    });

    test('table1이 없으면 ParseException', () {
      expect(
        () => SyllabusService.parseDetail('<html><body>없음</body></html>'),
        throwsA(isA<SyllabusParseException>()),
      );
    });
  });

  group('기기에 저장(90일)', () {
    var now = DateTime(2026, 11, 6, 9);
    late int calls;
    SyllabusService service() => SyllabusService(
      client: MockClient((request) async {
        calls++;
        return request.url.path.endsWith('Blsn020302.jsp')
            ? _euckr('syllabus_list_anonymized.html')
            : _euckr('syllabus_detail_anonymized.html');
      }),
      now: () => now,
    );
    Future<SyllabusDetail> open(SyllabusService s) => s.fetchSyllabus(
      course: _course(),
      year: 2026,
      semester: 2,
      jsessionId: 'J',
      wmonid: 'W',
      userId2: 'U',
    );

    setUp(() {
      calls = 0;
      now = DateTime(2026, 11, 6, 9);
    });

    test('앱을 다시 켜도(메모리 비움) 90일 안에는 요청 없이 같은 내용을 연다', () async {
      final first = await open(service());
      SyllabusService.clearCache();
      final second = await open(service());

      expect(calls, 2); // 처음 목록 1 + 상세 1, 두 번째는 0
      expect(second.info('담당교수'), first.info('담당교수'));
      expect(
        second.sections.map((s) => s.title),
        first.sections.map((s) => s.title),
      );
      expect(second.section('10.')!.weeks, first.section('10.')!.weeks);
      expect(
        second.section('7.')!.evaluations,
        first.section('7.')!.evaluations,
      );
      expect(
        second.section('3-1)')!.competencies,
        first.section('3-1)')!.competencies,
      );
      expect(second.section('1.')!.weeks, isNull);
    });

    test('89일째에는 아직 저장된 것을 쓴다', () async {
      await open(service());
      SyllabusService.clearCache();
      now = now.add(const Duration(days: 89));
      await open(service());

      expect(calls, 2);
    });

    test('90일이 지나면 목록과 상세를 새로 받는다', () async {
      await open(service());
      SyllabusService.clearCache();
      now = now.add(const Duration(days: 90));
      await open(service());

      expect(calls, 4);
    });
  });

  group('교양선택: 저장된 영역 목록 먼저 보기', () {
    // 영역 쿼리의 영역 코드 → 그 영역 목록에 들어 있는 "과목코드-분반".
    const areas = {
      'B42002': '900201-01',
      'B42003': '900301-01',
      'B42005': '900501-01',
    };
    late List<String> listAreas;

    String listHtml(String? key) {
      if (key == null) return '<html><body><table></table></body></html>';
      final p = key.split('-');
      final href =
          'Blsn020303.jsp?fhd_00=${p[0]}&fhd_01=${p[1]}'
          '&fhd_02=2026&fhd_03=2&fhd_04=1234567';
      return '<html><body><table><tr class="tr_a_chrm"><td>교선</td>'
          '<td><a href="$href">$key</a></td></tr></table></body></html>';
    }

    SyllabusService service() => SyllabusService(
      client: MockClient((request) async {
        if (!request.url.path.endsWith('Blsn020302.jsp')) {
          return _euckr('syllabus_detail_anonymized.html');
        }
        final area = request.url.queryParameters['ic_kwa_2']!.trim();
        listAreas.add(area);
        return http.Response.bytes(utf8.encode(listHtml(areas[area])), 200);
      }),
    );
    Future<SyllabusDetail> open(SyllabusService s, String key) {
      final p = key.split('-');
      return s.fetchSyllabus(
        course: _course(code: p[0], section: p[1], type: '교선'),
        year: 2026,
        semester: 2,
        jsessionId: 'J',
        wmonid: 'W',
        userId2: 'U',
      );
    }

    setUp(() => listAreas = []);

    test('뒤쪽 영역(5영역) 목록만 저장돼 있어도 앞 영역을 받지 않고 바로 찾는다', () async {
      final href =
          'Blsn020303.jsp?fhd_00=900501&fhd_01=01'
          '&fhd_02=2026&fhd_03=2&fhd_04=1234567';
      SharedPreferences.setMockInitialValues({
        'syllabus_list_2026:2:ic_kwa=B41002&ic_kwa_2=B42005%20': jsonEncode({
          'savedAt': DateTime.now().toIso8601String(),
          'data': {'900501-01': href},
        }),
      });

      await open(service(), '900501-01');

      expect(listAreas, isEmpty); // 예전 방식이면 1~4영역을 먼저 받았다
    });

    test('저장된 영역에 없으면 아직 안 받은 영역만 앞에서부터 받는다', () async {
      await open(service(), '900301-01'); // 1~3영역 저장
      listAreas.clear();

      await open(service(), '900501-01');

      expect(listAreas, ['B42004', 'B42005']);
    });
  });

  group('교양선택 영역 짝 만들기(fetchElectiveAreas)', () {
    // 1영역 목록에 900101-01, 6영역 목록에 900601-02가 있는 서버.
    MockClient server(List<Uri> requested) => MockClient((request) async {
      requested.add(request.url);
      final area = request.url.queryParameters['ic_kwa_2']!.trim();
      final key = switch (area) {
        'B42001' => '900101-01',
        'B42006' => '900601-02',
        _ => null,
      };
      if (key == null) {
        return http.Response('<html><body><table></table></body></html>', 200);
      }
      final p = key.split('-');
      return http.Response.bytes(
        utf8.encode(
          '<html><body><table><tr class="tr_a_chrm"><td>교선</td>'
          '<td><a href="Blsn020303.jsp?fhd_00=${p[0]}&fhd_01=${p[1]}'
          '&fhd_02=2026&fhd_03=2&fhd_04=1234567">$key</a></td></tr>'
          '</table></body></html>',
        ),
        200,
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });

    Future<Map<String, String>> fetch(SyllabusService s) =>
        s.fetchElectiveAreas(
          year: 2026,
          semester: 2,
          jsessionId: 'J',
          wmonid: 'W',
          userId2: 'U',
        );

    test('영역 쿼리에서 영역 글자를 뽑는다(숫자·영문 모두)', () {
      expect(
        SyllabusService.electiveAreaQueries.map(SyllabusService.areaIdOf),
        ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'A', 'B', 'C'],
      );
    });

    test('영역 목록 12개를 받아 과목코드-분반마다 영역을 붙인다', () async {
      final requested = <Uri>[];
      final areas = await fetch(SyllabusService(client: server(requested)));

      expect(areas, {'900101-01': '1', '900601-02': '6'});
      expect(requested, hasLength(12));
    });

    test('다시 부르면 저장된 목록을 써서 요청하지 않는다', () async {
      final requested = <Uri>[];
      await fetch(SyllabusService(client: server(requested)));
      SyllabusService.clearCache(); // 앱을 다시 켠 것처럼 메모리만 비운다.
      requested.clear();

      final areas = await fetch(SyllabusService(client: server(requested)));
      expect(areas, {'900101-01': '1', '900601-02': '6'});
      expect(requested, isEmpty);
    });

    test('빈 영역은 한 시간 뒤 다시 묻고, 받은 영역은 그대로 쓴다', () async {
      final requested = <Uri>[];
      var now = DateTime(2026, 12, 27, 9);
      SyllabusService service() =>
          SyllabusService(client: server(requested), now: () => now);
      await fetch(service());
      requested.clear();

      now = now.add(const Duration(minutes: 59));
      await fetch(service());
      expect(requested, isEmpty);

      now = now.add(const Duration(minutes: 1));
      await fetch(service());
      expect(requested, hasLength(10));
    });

    test('중간에 끊기면 그때까지 받은 영역만 돌려준다', () async {
      final requested = <Uri>[];
      final inner = server(requested);
      final areas = await fetch(
        SyllabusService(
          client: MockClient((request) async {
            // 1영역은 정상, 2영역에서 끊긴다.
            if (requested.isNotEmpty) throw Exception('끊김');
            return inner.get(request.url);
          }),
        ),
      );
      expect(areas, {'900101-01': '1'});
      expect(requested, hasLength(1));
    });
  });
}
