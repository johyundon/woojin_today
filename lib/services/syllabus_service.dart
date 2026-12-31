import 'dart:async';
import 'dart:convert';

import 'package:cp949_codec/cp949_codec.dart';
import 'package:flutter/foundation.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'course_catalog_service.dart';
import 'department_codes.dart';
import 'school_request_constants.dart';

/// 강의계획서 상단 정보 한 칸(예: 담당교수 → 김교수).
typedef SyllabusInfo = ({String label, String value});

/// 3-1) 핵심역량 표의 한 행.
typedef SyllabusCompetency = ({String name, String ratio, String goal});

/// 10. 주별 수업계획 표의 한 행.
typedef SyllabusWeek = ({
  String week,
  String topic,
  String content,
  String method,
});

/// 7. 학습 평가방법 표의 한 행. rowspan 묶음(예: 학습태도)은 [name]에
/// "학습태도 · 발표"처럼 합쳐 둔다.
typedef SyllabusEvaluation = ({String name, String ratio, String detail});

/// 번호 매겨진 절 하나(예: "1. 수업의 개요와 유용성").
class SyllabusSection {
  const SyllabusSection({
    required this.title,
    required this.bodyText,
    this.competencies,
    this.weeks,
    this.evaluations,
    this.records,
  });

  final String title;

  /// 절 안 모든 행의 텍스트(줄 단위).
  final String bodyText;

  /// "3-1)"/"3-2)" 절일 때만.
  final List<SyllabusCompetency>? competencies;

  /// "10." 절일 때만.
  final List<SyllabusWeek>? weeks;

  /// "7." 절일 때만.
  final List<SyllabusEvaluation>? evaluations;

  /// 칸 이름이 있는 표(수업방법, 교재, 과제)를 한 건씩 읽은 것. 한 건은 "칸 이름 → 값" 목록
  /// 이고 줄 번호와 빈칸은 뺀다.
  final List<List<SyllabusInfo>>? records;
}

class SyllabusDetail {
  const SyllabusDetail({required this.topInfo, required this.sections});

  final List<SyllabusInfo> topInfo;
  final List<SyllabusSection> sections;

  /// 상단 정보에서 [label] 값. 없거나 비어 있으면 null.
  String? info(String label) {
    for (final i in topInfo) {
      if (i.label == label && i.value.isNotEmpty) return i.value;
    }
    return null;
  }

  /// 제목이 [prefix]로 시작하는 첫 절. 없으면 null.
  SyllabusSection? section(String prefix) {
    for (final s in sections) {
      if (s.title.startsWith(prefix)) return s;
    }
    return null;
  }
}

sealed class SyllabusException implements Exception {
  const SyllabusException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 네트워크 연결 실패 또는 타임아웃.
class SyllabusNetworkException extends SyllabusException {
  const SyllabusNetworkException(super.message);
}

/// 서버가 200이 아닌 상태 코드로 응답한 경우.
class SyllabusServerException extends SyllabusException {
  const SyllabusServerException(super.message);
}

/// 응답은 받았지만 기대한 구조가 아닌 경우.
class SyllabusParseException extends SyllabusException {
  const SyllabusParseException(super.message);
}

/// 이 과목은 강의계획서를 찾을 방법이 없는 경우(교양선택 영역 코드 없음,
/// 학과 코드 없음, 목록에 과목이 없음 등). 다시 시도해도 결과가 같다.
class SyllabusUnavailableException extends SyllabusException {
  const SyllabusUnavailableException(super.message);
}

abstract class SyllabusServiceBase {
  Future<SyllabusDetail> fetchSyllabus({
    required CourseCatalogItem course,
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  });

  /// 교양선택 과목마다 영역("과목코드-분반" → "1"~"9", "A"~"C").
  /// 개설과목 자료엔 영역이 없어서(이수구분이 그냥 "교선") 영역 목록으로 만든다.
  Future<Map<String, String>> fetchElectiveAreas({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  });
}

/// 과목 하나의 강의계획서를 가져온다.
///
/// 상세 주소에 담당교수 번호(`fhd_04`)가 꼭 필요한데(비우면 빈 페이지가 옴 —
/// 2026-10-31 실제 확인), 이 번호는 분류별 강의계획서 목록에만 있다. 그래서
/// 과목의 이수구분으로 분류를 골라 목록 1번(학기·분류별로 저장해 재사용) →
/// 상세 1번 순서로 부른다. 명세서처럼 72개 분류를 전부 부르지 않는다.
class SyllabusService implements SyllabusServiceBase {
  SyllabusService({http.Client? client, DateTime Function()? now})
    : _client = client ?? http.Client(),
      _now = now ?? DateTime.now;

  final http.Client _client;
  final DateTime Function() _now;

  /// 기기에 저장한 목록·상세를 다시 쓰는 기간. 교수번호와 강의계획서 내용은
  /// 학기 중 거의 바뀌지 않아 한 학기 정도인 3개월(90일)로 둔다(사용자 요청).
  static const cacheDuration = Duration(days: 90);

  /// 빈 목록을 다시 쓰는 기간. 학교가 잠깐 빈 페이지를 줬거나 아직 안 올린
  /// 학기일 수 있어 짧게 둔다. 아예 저장하지 않으면 과목이 없는 영역까지 화면을
  /// 열 때마다 다시 묻게 된다.
  static const emptyCacheDuration = Duration(hours: 1);
  static const _listPrefsPrefix = 'syllabus_list_';

  /// 상세를 읽는 방법이 바뀌면 뒤 번호를 올린다. 예전 방법으로 읽어 기기에 저장한
  /// 결과를 다시 쓰지 않기 위해서다(5: 표를 한 건씩 묶어 읽음).
  static const _detailPrefsPrefix = 'syllabus_detail5_';

  static const _base = 'https://dreams2.daejin.ac.kr/sugang/center/';
  static const _userAgent = kMobileUserAgent;
  static const _fixedCookieFields = kDreams2FixedCookieFields;

  /// "연도:학기:분류쿼리" → {"과목코드-분반": 상세 상대경로}. 공개 데이터라
  /// 로그인 사용자와 상관없이 앱 실행 동안 재사용한다.
  static final Map<String, Map<String, String>> _listCache = {};

  /// 상세 주소 → 결과. 같은 강의계획서를 다시 열 때 요청하지 않는다.
  static final Map<String, SyllabusDetail> _detailCache = {};

  /// 테스트용: 저장해 둔 목록/상세를 비운다.
  static void clearCache() {
    _listCache.clear();
    _detailCache.clear();
  }

  /// 과목의 이수구분/개설학과로 목록 조회 쿼리(`ic_kwa...`)를 만든다.
  /// 만들 수 없으면 null.
  ///
  /// 학과 코드 뒤 공백(`%20`)은 Notion 명세의 실제 요청 예시를 따른 것이다.
  static String? categoryQuery(CourseCatalogItem course) {
    final type = course.courseType.trim();
    if (type.startsWith('교필')) return 'ic_kwa=B41001';
    if (type.startsWith('교직')) return 'ic_kwa=B41004';
    if (type.startsWith('일선')) return 'ic_kwa=B41020';
    if (type.startsWith('전')) return departmentQuery(course);
    return null;
  }

  /// 개설학과의 전공 목록 쿼리. 학과를 모르면 null.
  static String? departmentQuery(CourseCatalogItem course) {
    final code =
        kDepartmentCodes[fixDepartmentName(course.department?.trim() ?? '')];
    if (code == null) return null;
    return 'ic_kwa=B41005&ic_kwa_1=$code%20';
  }

  /// 교양선택 과목인지. 이 과목은 [categoryQuery] 대신 영역 목록을 뒤진다.
  static bool isElective(CourseCatalogItem course) {
    final type = course.courseType.trim();
    return type.startsWith('교선') || type.startsWith('교양선택');
  }

  /// 교양선택 영역 목록 쿼리. 현재 쓰는 제1~제C 영역만, 앞 번호부터.
  ///
  /// 코드는 학교 강의계획서 검색 화면(`Blsn020301.jsp`) 스크립트에서 가져왔다
  /// (2026-11-06 실제 응답 확인). 같은 화면에 옛 분류로 보이는 코드 7개
  /// (B42010~12, B42020~21, B42030~31)도 있지만, 요청 수를 줄이려고 뺐다.
  /// 코드 뒤 공백(`%20`)은 검색 화면의 실제 값을 따른 것이다.
  static const electiveAreaQueries = [
    'ic_kwa=B41002&ic_kwa_2=B42001%20', // 제1영역: 인간과소통
    'ic_kwa=B41002&ic_kwa_2=B42002%20', // 제2영역: 사회와경제
    'ic_kwa=B41002&ic_kwa_2=B42003%20', // 제3영역: 과학과기술
    'ic_kwa=B41002&ic_kwa_2=B42004%20', // 제4영역: 예술과문화
    'ic_kwa=B41002&ic_kwa_2=B42005%20', // 제5영역: 융합과혁신
    'ic_kwa=B41002&ic_kwa_2=B42006%20', // 제6영역: AI·디지털리터러시
    'ic_kwa=B41002&ic_kwa_2=B42007%20', // 제7영역: 기타(평생교육사,취업스쿨)
    'ic_kwa=B41002&ic_kwa_2=B42008%20', // 제8영역: 사회봉사
    'ic_kwa=B41002&ic_kwa_2=B42009%20', // 제9영역: 전공탐색
    'ic_kwa=B41002&ic_kwa_2=B4200A%20', // 제A영역: 위성강의및인터넷
    'ic_kwa=B41002&ic_kwa_2=B4200B%20', // 제B영역: 기타
    'ic_kwa=B41002&ic_kwa_2=B4200C%20', // 제C영역: DUCC
  ];

  /// 영역 목록 쿼리에서 영역 이름표 글자("B42001%20" → "1", "B4200A%20" → "A").
  static String areaIdOf(String query) =>
      query.substring(query.length - '%20'.length - 1, query.length - 3);

  /// [categoryQuery]가 null일 때 사용자에게 보여줄 이유.
  static String unavailableReason(CourseCatalogItem course) {
    final type = course.courseType.trim();
    final department = course.department?.trim() ?? '';
    if (type.startsWith('전') && department.isEmpty) {
      // 예전에 저장한 시간표나 검색에서 담은 과목은 개설학과 정보가 없다.
      return '학과 정보가 없어 강의계획서를 찾을 수 없어요.\n'
          '"내 시간표 불러오기"로 다시 불러오면 열 수 있어요.';
    }
    if (type.startsWith('전')) {
      return '$department의 강의계획서 목록을 찾을 수 없어요.';
    }
    return '이 과목은 강의계획서를 찾을 수 없어요.';
  }

  @override
  Future<SyllabusDetail> fetchSyllabus({
    required CourseCatalogItem course,
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) async {
    final cookie =
        'JSESSIONID=$jsessionId; user_id=$userId2; userId=$userId2; '
        '$_fixedCookieFields; WMONID=$wmonid';
    final key = '${course.courseCode}-${course.section}';

    String? href;
    if (isElective(course)) {
      // 과목이 어느 영역인지 몰라서 영역 목록을 하나씩 받아 보며 찾는다.
      // 1) 이미 저장된 영역 목록을 요청 없이 먼저 뒤지고, 2) 없을 때만 아직
      // 안 받은 영역을 앞에서부터 받아 찾는 즉시 멈춘다. 그래야 같은 학기의
      // 다른 교양 과목을 열 때 이미 받은 목록 덕에 요청이 거의 없다.
      final notStored = <String>[];
      for (final area in electiveAreaQueries) {
        final stored = await _storedLinks(year, semester, area);
        if (stored == null) {
          notStored.add(area);
        } else if (stored.containsKey(key)) {
          href = stored[key];
          break;
        }
      }
      if (href == null) {
        for (final area in notStored) {
          href = (await _links(year, semester, area, cookie))[key];
          if (href != null) break;
        }
      }
      if (href == null) {
        throw const SyllabusUnavailableException('교양선택 영역 목록에서 이 과목을 찾지 못했어요.');
      }
    } else {
      final category = categoryQuery(course);
      if (category == null) {
        throw SyllabusUnavailableException(unavailableReason(course));
      }
      href = (await _links(year, semester, category, cookie))[key];
      // 일선처럼 다른 학과 전공을 듣는 과목은 분류 목록이 아니라 개설학과의
      // 전공 목록에 있다(2026-11-01 실제 일선 과목에서 확인). 이때만 한 번 더 찾는다.
      final department = departmentQuery(course);
      if (href == null && department != null && department != category) {
        href = (await _links(year, semester, department, cookie))[key];
      }
      if (href == null) {
        throw const SyllabusUnavailableException('강의계획서 목록에 이 과목이 없어요.');
      }
    }

    final detailUri = Uri.parse('${_base}Blsn020302.jsp').resolve(href);
    final detailKey = detailUri.toString();
    final cached = _detailCache[detailKey];
    if (cached != null) return cached;
    final prefsKey = '$_detailPrefsPrefix$detailKey';
    final stored = await _readStored(prefsKey);
    if (stored != null) {
      final detail = _detailFromJson(stored as Map<String, dynamic>);
      _detailCache[detailKey] = detail;
      return detail;
    }
    final detail = parseDetail(await _get(detailUri, cookie));
    _detailCache[detailKey] = detail;
    await _writeStored(prefsKey, _detailToJson(detail));
    return detail;
  }

  /// 영역 목록 12개를 차례로 받는다(강의계획서를 열 때 쓰는 목록과 같아서
  /// 기기에 저장된 것은 요청 없이 다시 쓴다, [cacheDuration]). 학교 서버에
  /// 한꺼번에 몰리지 않게 하나씩 부르고, 하나라도 실패하면 그때까지 받은
  /// 영역만 돌려준다 — 영역이 비어도 검색 자체는 막지 않는다.
  @override
  Future<Map<String, String>> fetchElectiveAreas({
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
  }) async {
    final cookie =
        'JSESSIONID=$jsessionId; user_id=$userId2; userId=$userId2; '
        '$_fixedCookieFields; WMONID=$wmonid';
    final result = <String, String>{};
    for (final query in electiveAreaQueries) {
      final Map<String, String> links;
      try {
        links = await _links(year, semester, query, cookie);
      } catch (e) {
        debugPrint('[Syllabus] 교양 영역 목록 받기 실패: $e');
        break;
      }
      final area = areaIdOf(query);
      for (final key in links.keys) {
        result.putIfAbsent(key, () => area);
      }
    }
    return result;
  }

  /// 학기·분류별 목록({"과목코드-분반": 상세 링크}). 한 번 받은 목록은 재사용한다.
  /// 메모리나 기기에 저장된 목록. 요청은 하지 않으며 없으면 null.
  Future<Map<String, String>?> _storedLinks(
    int year,
    int semester,
    String category,
  ) async {
    final listKey = '$year:$semester:$category';
    final cached = _listCache[listKey];
    if (cached != null) return cached;
    final stored = await _readStored('$_listPrefsPrefix$listKey');
    if (stored == null) return null;
    final links = (stored as Map<String, dynamic>).cast<String, String>();
    if (links.isNotEmpty) _listCache[listKey] = links;
    return links;
  }

  Future<Map<String, String>> _links(
    int year,
    int semester,
    String category,
    String cookie,
  ) async {
    final stored = await _storedLinks(year, semester, category);
    if (stored != null) return stored;
    final listKey = '$year:$semester:$category';
    final prefsKey = '$_listPrefsPrefix$listKey';
    final listUri = Uri.parse(
      '${_base}Blsn020302.jsp?fhd_yyyy=$year&fhd_shtm=$semester&$category',
    );
    final links = parseList(await _get(listUri, cookie));
    if (links.isNotEmpty) _listCache[listKey] = links;
    await _writeStored(prefsKey, links);
    return links;
  }

  /// 기기에 저장된 값([cacheDuration] 안의 것만). 없거나 못 읽으면 null.
  Future<Object?> _readStored(String key) async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key);
      if (raw == null) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final savedAt = DateTime.parse(json['savedAt'] as String);
      if (_now().difference(savedAt) >= cacheDuration) return null;
      final data = json['data'];
      if (data is Map &&
          data.isEmpty &&
          _now().difference(savedAt) >= emptyCacheDuration) {
        return null;
      }
      return data;
    } catch (e) {
      // 못 읽어도 서버에서 새로 받으면 되므로 조회를 막지 않는다.
      debugPrint('[Syllabus] 저장된 값 읽기 실패: $e');
      return null;
    }
  }

  Future<void> _writeStored(String key, Object data) async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        key,
        jsonEncode({'savedAt': _now().toIso8601String(), 'data': data}),
      );
    } catch (e) {
      debugPrint('[Syllabus] 저장 실패: $e');
    }
  }

  static Map<String, Object?> _detailToJson(SyllabusDetail d) => {
    'top': [
      for (final i in d.topInfo) [i.label, i.value],
    ],
    'sections': [
      for (final s in d.sections)
        {
          't': s.title,
          'b': s.bodyText,
          if (s.competencies != null)
            'c': [
              for (final c in s.competencies!) [c.name, c.ratio, c.goal],
            ],
          if (s.weeks != null)
            'w': [
              for (final w in s.weeks!) [w.week, w.topic, w.content, w.method],
            ],
          if (s.evaluations != null)
            'e': [
              for (final e in s.evaluations!) [e.name, e.ratio, e.detail],
            ],
          if (s.records != null)
            'r': [
              for (final record in s.records!)
                [
                  for (final f in record) [f.label, f.value],
                ],
            ],
        },
    ],
  };

  static SyllabusDetail _detailFromJson(Map<String, dynamic> j) {
    List<String> row(Object? r) => (r as List<dynamic>).cast<String>();
    return SyllabusDetail(
      topInfo: [
        for (final r in j['top'] as List<dynamic>)
          (label: row(r)[0], value: row(r)[1]),
      ],
      sections: [
        for (final s
            in (j['sections'] as List<dynamic>).cast<Map<String, dynamic>>())
          SyllabusSection(
            title: s['t'] as String,
            bodyText: s['b'] as String,
            competencies: s['c'] == null
                ? null
                : [
                    for (final r in s['c'] as List<dynamic>)
                      (name: row(r)[0], ratio: row(r)[1], goal: row(r)[2]),
                  ],
            weeks: s['w'] == null
                ? null
                : [
                    for (final r in s['w'] as List<dynamic>)
                      (
                        week: row(r)[0],
                        topic: row(r)[1],
                        content: row(r)[2],
                        method: row(r)[3],
                      ),
                  ],
            evaluations: s['e'] == null
                ? null
                : [
                    for (final r in s['e'] as List<dynamic>)
                      (name: row(r)[0], ratio: row(r)[1], detail: row(r)[2]),
                  ],
            records: s['r'] == null
                ? null
                : [
                    for (final record in s['r'] as List<dynamic>)
                      [
                        for (final f in record as List<dynamic>)
                          (label: row(f)[0], value: row(f)[1]),
                      ],
                  ],
          ),
      ],
    );
  }

  Future<String> _get(Uri uri, String cookie) async {
    http.Response response;
    try {
      response = await _client
          .get(uri, headers: {'Cookie': cookie, 'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 15));
    } on TimeoutException catch (e) {
      throw SyllabusNetworkException('요청 시간 초과: $e');
    } catch (e) {
      throw SyllabusNetworkException('네트워크 오류: $e');
    }
    if (response.statusCode != 200) {
      throw SyllabusServerException('서버 오류 (${response.statusCode})');
    }
    return _decode(response);
  }

  /// 실제 응답은 목록·상세 모두 `charset=euc-kr`였다. 헤더를 우선 따르고,
  /// 실패하면 EUC-KR → UTF-8 순으로 시도한다(dreams2는 엔드포인트마다 다름).
  String _decode(http.Response response) {
    final ct = response.headers['content-type']?.toLowerCase() ?? '';
    final bytes = response.bodyBytes;
    if (ct.contains('utf-8')) {
      try {
        return utf8.decode(bytes);
      } catch (_) {}
    }
    try {
      return cp949.decode(bytes);
    } catch (_) {}
    try {
      return utf8.decode(bytes);
    } catch (_) {
      // 읽을 수 없는 글자가 하나 섞였다고 전체가 깨지지 않게, 그 글자만 버린다.
      return _decodeSkippingInvalid(bytes);
    }
  }

  static String _decodeSkippingInvalid(List<int> bytes) {
    final out = StringBuffer();
    for (var i = 0; i < bytes.length;) {
      final length = bytes[i] < 0x80 ? 1 : 2;
      if (i + length > bytes.length) break;
      try {
        out.write(cp949.decode(bytes.sublist(i, i + length)));
        i += length;
      } catch (_) {
        i++;
      }
    }
    return out.toString();
  }

  static final _detailLink = RegExp(r'Blsn020303\.jsp\?', caseSensitive: false);

  /// 목록 응답에서 {"과목코드-분반": 상세 상대경로}를 뽑는다. 링크 글자가
  /// 과목명일 수도 있어서, 키는 링크 주소의 fhd_00(과목코드)/fhd_01(분반)로
  /// 만든다.
  static Map<String, String> parseList(String body) {
    final document = html_parser.parse(body);
    final result = <String, String>{};
    for (final a in document.querySelectorAll('tr.tr_a_chrm a[href]')) {
      final href = a.attributes['href']!.trim();
      if (!_detailLink.hasMatch(href)) continue;
      final query = Uri.parse(href).queryParameters;
      final code = query['fhd_00']?.trim();
      final section = query['fhd_01']?.trim();
      if (code == null || code.isEmpty || section == null) continue;
      result.putIfAbsent('$code-$section', () => href);
    }
    return result;
  }

  static final _sectionTitle = RegExp(r'^\d+[.\-]');

  /// 상세 응답을 상단 정보 + 번호 매겨진 절로 나눈다(Notion 상세 조회 명세).
  static SyllabusDetail parseDetail(String body) {
    // <br>을 줄바꿈으로 바꿔야 "인문학관<br>427 호"가 붙어 버리지 않는다.
    final document = html_parser.parse(
      body.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n'),
    );

    final topTable = document.querySelector('table.table1');
    if (topTable == null) {
      throw const SyllabusParseException('강의계획서 형식이 예상과 달라요.');
    }
    final topInfo = <SyllabusInfo>[];
    final topRows = topTable.querySelectorAll('tr');
    for (final row in topRows.skip(1)) {
      final cells = _tds(row);
      for (var i = 0; i + 1 < cells.length; i += 2) {
        final label = _oneLine(cells[i].text).replaceAll(' ', '');
        if (label.isEmpty) continue;
        topInfo.add((label: label, value: _oneLine(cells[i + 1].text)));
      }
    }

    return SyllabusDetail(topInfo: topInfo, sections: _parseSections(document));
  }

  static List<SyllabusSection> _parseSections(dom.Document document) {
    dom.Element? firstTitle;
    for (final b in document.querySelectorAll('b')) {
      if (_sectionTitle.hasMatch(_oneLine(b.text)) &&
          !_hasTable(_closest(b, 'tr'))) {
        firstTitle = b;
        break;
      }
    }
    final titleRow = _closest(firstTitle, 'tr');
    final rowParent = titleRow?.parent;
    if (rowParent == null) return const [];

    final sections = <SyllabusSection>[];
    String? title;
    final lines = <String>[];
    List<SyllabusCompetency>? competencies;
    List<SyllabusWeek>? weeks;
    List<SyllabusEvaluation>? evaluations;
    List<List<SyllabusInfo>>? records;

    void flush() {
      if (title != null &&
          (lines.isNotEmpty ||
              competencies != null ||
              weeks != null ||
              evaluations != null)) {
        sections.add(
          SyllabusSection(
            title: title!,
            bodyText: lines.join('\n'),
            competencies: competencies,
            weeks: weeks,
            evaluations: evaluations,
            records: records,
          ),
        );
      }
      lines.clear();
      competencies = null;
      weeks = null;
      evaluations = null;
      records = null;
    }

    for (final row in rowParent.children.where((e) => e.localName == 'tr')) {
      final b = row.querySelector('b');
      final bText = b == null ? '' : _oneLine(b.text);
      // 본문은 안쪽 표에 들어 있다. 교수가 본문에 굵게 쓴 "1. ..."은 제목이 아니다.
      if (_sectionTitle.hasMatch(bText) && !_hasTable(row)) {
        flush();
        title = bText;
        continue;
      }
      final current = title;
      if (current == null) continue;

      // 고르는 표(수업형태·수업방법·수업매체)는 ●가 있는 것만 읽는다.
      final chosen = RegExp(r'^[456]\.').hasMatch(current)
          ? _parseChoices(row)
          : null;
      lines.addAll(chosen ?? _tableLines(row));
      if (chosen != null && current.startsWith('5.')) {
        (records ??= []).addAll([
          for (final [name, ...description] in chosen.map((c) => c.split('\n')))
            [
              (label: '방법', value: name),
              if (description.isNotEmpty)
                (label: '설명', value: description.join(' ')),
            ],
        ]);
      }
      // 표에서 한 줄도 못 읽었으면 null로 두어 화면이 본문을 대신 보여주게 한다.
      if (current.startsWith('10.')) {
        final parsed = _parseWeeks(row);
        if (parsed.isNotEmpty) (weeks ??= []).addAll(parsed);
      } else if (current.startsWith('7.')) {
        final parsed = _parseEvaluations(row);
        if (parsed.isNotEmpty) (evaluations ??= []).addAll(parsed);
      } else if (current.startsWith('3-1)') || current.startsWith('3-2)')) {
        final parsed = _parseCompetencies(row);
        if (parsed.isNotEmpty) (competencies ??= []).addAll(parsed);
      } else if (current.startsWith('8.') || current.startsWith('9.')) {
        final parsed = _parseRecords(row);
        if (parsed.isNotEmpty) (records ??= []).addAll(parsed);
      }
    }
    flush();
    return sections;
  }

  static bool _hasTable(dom.Element? e) => e?.querySelector('table') != null;

  /// 고른 칸의 표시. 학교는 ●를 쓴다.
  static final _strongMark = RegExp(r'^[●◎◉■◆★✓✔√☑]$');

  /// ●가 하나도 없을 때만 고른 표시로 보는 글자.
  static final _weakMark = RegExp(r'^[○OoVvㅇ]$');
  static final _markInParens = RegExp(r'([^()\n]+)\(([^()\n]*)\)');

  /// 고르는 표에서 고른 것만 한 줄씩. 고르는 표가 아니면 null.
  ///
  /// 모양이 세 가지다. "이론수업( ● ) 실습( )"처럼 괄호 안에 표시하거나(수업형태),
  /// 이름 옆 칸에 표시하거나(수업방법, 다음 칸은 설명), 이름 아랫줄에
  /// 표시한다(수업매체).
  static List<String>? _parseChoices(dom.Element row) {
    final rows = _innerRows(row);
    final cellTexts = [
      for (final cells in rows) [for (final c in cells) _oneLine(c.text)],
    ];
    final all = cellTexts.expand((c) => c);

    final pairs = [
      for (final text in all)
        for (final m in _markInParens.allMatches(text))
          (name: m.group(1)!.trim(), inner: m.group(2)!.trim()),
    ];
    final candidates = [...all, ...pairs.map((p) => p.inner)];
    final mark = candidates.any(_strongMark.hasMatch) ? _strongMark : _weakMark;
    if (pairs.any((p) => mark.hasMatch(p.inner))) {
      return [
        for (final p in pairs)
          if (mark.hasMatch(p.inner))
            p.name
          else if (p.name.startsWith('기타') && p.inner.isNotEmpty)
            '${p.name}: ${p.inner}',
      ];
    }
    if (!all.any(mark.hasMatch)) {
      // 표인데 표시가 하나도 없으면, 고를 수 있는 것을 전부 늘어놓지 않는다.
      return rows.any((cells) => cells.length > 1) ? ['표시된 항목이 없어요.'] : null;
    }

    final result = <String>[];
    // 이름 줄(표시가 없는 바로 윗줄)의 칸 시작 위치 → 이름.
    var above = <int, String>{};
    for (var r = 0; r < rows.length; r++) {
      final texts = cellTexts[r];
      final starts = _columnStarts(rows[r]);
      bool isMarkOrEmpty(String t) => t.isEmpty || mark.hasMatch(t);
      // 이름이 윗줄에 있는 줄: 표시만 있거나, 첫 칸만 "사용"처럼 줄 이름이다.
      final namesAbove =
          texts.every(isMarkOrEmpty) ||
          (texts.length > 2 &&
              texts.skip(1).every(isMarkOrEmpty) &&
              [
                for (var i = 0; i < texts.length; i++)
                  if (mark.hasMatch(texts[i])) above[starts[i]] ?? '',
              ].every((name) => !isMarkOrEmpty(name)));
      for (var i = 0; i < texts.length; i++) {
        if (!mark.hasMatch(texts[i])) continue;
        final name = namesAbove
            ? above[starts[i]]
            : (i > 0 ? texts[i - 1] : '');
        if (name == null || name.isEmpty) continue;
        final last = i == texts.length - 2 && !namesAbove ? texts.last : '';
        result.add(last.isEmpty ? name : '$name\n$last');
      }
      // 직접 적은 매체: "기타1 | 태블릿".
      for (var i = 0; i + 1 < texts.length; i++) {
        final typed = texts[i + 1];
        if (_etc.hasMatch(texts[i]) &&
            !isMarkOrEmpty(typed) &&
            !_etc.hasMatch(typed)) {
          result.add(typed);
        }
      }
      if (!namesAbove) {
        above = {for (var i = 0; i < texts.length; i++) starts[i]: texts[i]};
      }
    }
    return result.isEmpty ? null : result;
  }

  static final _etc = RegExp(r'^기타\s*\d*$');

  /// 학교 자료에 "A / B / A / B"처럼 같은 말이 두 번 이어진 것을 한 번으로 줄인다.
  static String _withoutRepeat(String text) {
    final parts = text.split(RegExp(r'\s+/\s+|\n'));
    final half = parts.length ~/ 2;
    if (parts.length.isOdd ||
        !listEquals(parts.sublist(0, half), parts.sublist(half))) {
      return text;
    }
    return parts.sublist(0, half).join(text.contains('\n') ? '\n' : ' / ');
  }

  /// 칸마다 표에서 몇 번째 열에서 시작하는지(colspan을 센다).
  static List<int> _columnStarts(List<dom.Element> cells) {
    final starts = <int>[];
    var at = 0;
    for (final c in cells) {
      starts.add(at);
      at += int.tryParse(c.attributes['colspan'] ?? '') ?? 1;
    }
    return starts;
  }

  /// 절 안에서 표를 품지 않은 가장 안쪽 줄들의 칸.
  static List<List<dom.Element>> _innerRows(dom.Element row) => [
    for (final tr in [row, ...row.querySelectorAll('tr')])
      if (!_hasTable(tr)) _tds(tr),
  ];

  static bool _isHeaderCell(dom.Element td) =>
      td.classes.contains('tr_chrm3_n') ||
      (td.parent?.classes.contains('tr_chrm3_n') ?? false);

  /// 표를 사람이 읽을 줄로 바꾼다. 칸이 하나면 그 글을 그대로 쓰고, 칸이 여럿이면
  /// 한 건을 한 묶음으로 쓴다(교재: "주교재 · 가상 자바 · 김가상"). 이름만 있는
  /// 머리 줄과 빈칸은 뺀다. 묶음 사이에는 빈 줄을 하나 둔다.
  static List<String> _tableLines(dom.Element row) {
    final result = <String>[];
    List<String>? header;
    for (final cells in _innerRows(row)) {
      final filled = cells.where((c) => _oneLine(c.text).isNotEmpty).toList();
      if (filled.isEmpty) continue;
      if (cells.length == 1) {
        result.addAll(_lines(_blockText(cells.single)));
        continue;
      }
      if (cells.every((c) => _oneLine(c.text).isEmpty || _isHeaderCell(c))) {
        header = [for (final c in cells) _oneLine(c.text).replaceAll(' ', '')];
        continue;
      }
      final record = _record(cells, header);
      if (record.isEmpty) continue;
      if (result.isNotEmpty) result.add('');
      result.addAll(record);
    }
    return result;
  }

  /// 여러 칸짜리 한 줄을 묶음 하나로. 짧은 칸은 첫 줄에 "·"로 잇고, 여러 줄이거나
  /// 긴 칸은 아래에 따로 쓴다.
  static List<String> _record(List<dom.Element> cells, List<String>? header) {
    final short = <String>[];
    final long = <String>[];
    final names = header?.length == cells.length ? header : null;
    for (var i = 0; i < cells.length; i++) {
      final lines = _lines(_blockText(cells[i]));
      final text = lines.join(' ');
      final name = names?[i] ?? '';
      // "월 일"처럼 숫자를 안 적은 날짜 칸과 줄 번호는 내용이 아니다.
      if (text.isEmpty || _blankForm.hasMatch(text)) continue;
      if (_rowNumberName.hasMatch(name) && text.length <= 3) continue;
      if (_dueName.hasMatch(name)) {
        long.add('$name: ${_date(text)}');
      } else if (lines.length > 1 || text.length > 40) {
        long.addAll(lines);
      } else {
        short.add(text);
      }
    }
    return [if (short.isNotEmpty) short.join(' · '), ...long];
  }

  /// "09월01일" → "9월 1일"
  static String _date(String text) => text.replaceAllMapped(
    RegExp(r'0?(\d+)\s*월\s*0?(\d+)\s*일'),
    (m) => '${m[1]}월 ${m[2]}일',
  );

  /// 머리 줄에 칸 이름이 있는 표를 한 건씩. 머리 줄이 없거나 표가 아닌 줄에 글이
  /// 있으면 빈 목록(이때는 화면이 본문을 보여준다).
  static List<List<SyllabusInfo>> _parseRecords(dom.Element row) {
    final result = <List<SyllabusInfo>>[];
    List<String>? header;
    for (final cells in _innerRows(row)) {
      final texts = [for (final c in cells) _oneLine(_blockText(c))];
      if (texts.every((t) => t.isEmpty)) continue;
      if (cells.length > 1 &&
          [
            for (var i = 0; i < cells.length; i++)
              texts[i].isEmpty || _isHeaderCell(cells[i]),
          ].every((isHeader) => isHeader)) {
        header = [for (final t in texts) t.replaceAll(' ', '')];
        continue;
      }
      if (header == null || header.length != cells.length) return const [];
      final record = <SyllabusInfo>[
        for (var i = 0; i < cells.length; i++)
          if (!_blankForm.hasMatch(texts[i]) &&
              !(_rowNumberName.hasMatch(header[i]) && texts[i].length <= 3))
            (
              label: header[i],
              value: _dueName.hasMatch(header[i])
                  ? _date(texts[i])
                  : _lines(_blockText(cells[i])).join('\n'),
            ),
      ];
      if (record.isNotEmpty) result.add(record);
    }
    return result;
  }

  static final _blankForm = RegExp(r'^[\s년월일시분~\-./:()]*$');
  static final _rowNumberName = RegExp(r'^(번호|순번|연번|No\.?)$');
  static final _dueName = RegExp(r'(기한|마감|일자|날짜|제출일)');

  /// 문단이나 목록이 나뉜 곳에 줄바꿈을 넣은 글. `text`만 쓰면 `<p>가</p><p>나</p>`가
  /// "가나"로 붙는다.
  static String _blockText(dom.Node node) {
    if (node is dom.Text) return node.text;
    final text = node.nodes.map(_blockText).join();
    const blocks = {'p', 'div', 'li', 'tr', 'ul', 'ol', 'h1', 'h2', 'h3', 'h4'};
    return node is dom.Element && blocks.contains(node.localName)
        ? '\n$text\n'
        : text;
  }

  /// "1", "1주", "15주차", "1~2", "15-16주".
  static final _week = RegExp(r'^(\d+(?:\s*[~\-,]\s*\d+)?)\s*(?:주차?)?$');

  static List<SyllabusWeek> _parseWeeks(dom.Element row) {
    final result = <SyllabusWeek>[];
    for (final tr in row.querySelectorAll('tr')) {
      final cells = _tds(tr);
      if (cells.length < 4) continue;
      final week = _week.firstMatch(_oneLine(cells[0].text))?.group(1);
      if (week == null) continue;
      final topic = _oneLine(_blockText(cells[1]));
      final content = _withoutRepeat(_lines(_blockText(cells[2])).join('\n'));
      // 주차 번호만 있고 비어 있는 줄은 뺀다.
      if (topic.isEmpty && content.isEmpty) continue;
      result.add((
        week: week.replaceAll(' ', ''),
        topic: topic,
        content: content,
        method: _oneLine(cells[3].text),
      ));
    }
    return result;
  }

  static final _ratio = RegExp(r'^(\d+(?:\.\d+)?)\s*%?$');

  /// rowspan으로 묶인 그룹(예: "학습태도" 아래 발표/토의...)은 다음 행에
  /// 그룹 칸이 없으므로, 남은 rowspan 수만큼 그룹 이름을 이어받는다.
  static List<SyllabusEvaluation> _parseEvaluations(dom.Element row) {
    final result = <SyllabusEvaluation>[];
    String? group;
    var groupRowsLeft = 0;
    for (final tr in row.querySelectorAll('tr')) {
      final cells = _tds(tr);
      final ratioIndex = cells.indexWhere(
        (c) => _ratio.hasMatch(_oneLine(c.text)),
      );
      if (ratioIndex < 1) continue;
      final names = cells.sublist(0, ratioIndex);
      String name;
      if (names.length >= 2) {
        group = _oneLine(names[0].text);
        groupRowsLeft =
            (int.tryParse(names[0].attributes['rowspan'] ?? '') ?? 1) - 1;
        name = '$group · ${_oneLine(names[1].text)}';
      } else if (groupRowsLeft > 0 && group != null) {
        groupRowsLeft--;
        name = '$group · ${_oneLine(names[0].text)}';
      } else {
        name = _oneLine(names[0].text);
      }
      result.add((
        name: name,
        ratio:
            '${_ratio.firstMatch(_oneLine(cells[ratioIndex].text))!.group(1)}%',
        detail: ratioIndex + 1 < cells.length
            ? _oneLine(_blockText(cells[ratioIndex + 1]))
            : '',
      ));
    }
    return result;
  }

  /// 핵심역량 표에서 "역량 | 비율(%) | 수업목표" 행만 고른다. 같은 표 아래쪽
  /// "6대 핵심역량 정의" 행은 비율 칸에 %가 없어 걸러진다.
  static List<SyllabusCompetency> _parseCompetencies(dom.Element row) {
    final result = <SyllabusCompetency>[];
    for (final tr in row.querySelectorAll('tr')) {
      final cells = _tds(tr);
      if (cells.length != 3) continue;
      final ratio = _oneLine(cells[1].text);
      if (!ratio.contains('%')) continue;
      result.add((
        // 전공역량 이름 끝에 학교가 붙여 둔 %는 뺀다("웹개발%").
        name: _oneLine(cells[0].text).replaceFirst(RegExp(r'\s*%$'), ''),
        ratio: ratio,
        goal: _oneLine(_blockText(cells[2])),
      ));
    }
    return result;
  }

  static List<dom.Element> _tds(dom.Element tr) =>
      tr.children.where((e) => e.localName == 'td').toList();

  static dom.Element? _closest(dom.Element? e, String tag) {
    var node = e?.parent;
    while (node != null && node.localName != tag) {
      node = node.parent;
    }
    return node;
  }

  /// 줄 단위로 나눠 공백을 정리하고 빈 줄을 버린다.
  ///
  /// 한글 문서에서 붙여 넣은 글머리표(사용자 정의 글자)는 휴대폰에서 네모로 나와
  /// "•"로 바꾸고, 보이지 않는 글자는 지운다.
  static List<String> _lines(String text) => text
      .replaceAll(RegExp('[\uE000-\uF8FF]'), '• ')
      .replaceAll(RegExp('[\u200B-\u200D\uFEFF]'), '')
      .replaceAll(' ', ' ')
      .split('\n')
      .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((l) => l.isNotEmpty)
      .toList();

  static String _oneLine(String text) => _lines(text).join(' ');
}
