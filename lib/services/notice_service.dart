import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/notice/models/notice_item.dart';
import 'host_cookie_jar.dart';
import 'http_timeout.dart';
import 'school_request_constants.dart';

/// 실제 데이터로 연결된 게시판(명세: 상세_2 "공지" 5·7번, 06 종합강의시간표).
enum NoticeBoard {
  /// 학사공지(게시판 188). 로그인 불필요.
  academic('/daejin/1003/subview.do', NoticeTag.academic),

  /// 일반공지(게시판 189). 로그인 불필요. 마일리지장학 공지도 이 게시판에
  /// 함께 올라온다.
  general('/daejin/1002/subview.do', NoticeTag.general),

  /// 장학공지(게시판 193). 로그인 불필요.
  scholarship('/daejin/1004/subview.do', NoticeTag.scholarship),

  /// 취업공지(게시판 194). 로그인 불필요.
  career('/daejin/1005/subview.do', NoticeTag.career),

  /// 종합강의시간표 공지. **로그인한 사람만** 볼 수 있다 — 로그인 정보 없이
  /// 요청하면 상태 200에 "접근 권한이 없습니다."만 담겨 온다(2026-11-06 직접
  /// 확인). 그래서 로그인 때 홈페이지가 준 쿠키를 실어 보낸다([NoticeService.new]).
  timetable(
    '/daejin/7482/subview.do',
    NoticeTag.timetable,
    requiresLogin: true,
  ),

  /// 마일리지장학 공지(게시판 189를 검색어 "마일리지장학"으로 거른 목록).
  /// 같은 글이 [general]에도 있어서 공지 목록에는 넣지 않고([listed]) 마일리지
  /// 화면에서만 쓴다.
  /// enc는 명세의 고정값이다. 명세의 조립 규칙으로 다시 만들면 인코딩 차이로 값이
  /// 달라질 수 있어 고정값을 그대로 쓴다.
  mileage(
    '/daejin/1002/subview.do?enc=Zm5jdDF8QEB8JTJGYmJzJTJGZGFlamluJTJGMTg5JTJGYXJ0Y2xMaXN0LmRvJTNGYmJzQ2xTZXElM0QlMjZiYnNPcGVuV3JkU2VxJTNEJTI2aXNWaWV3TWluZSUzRGZhbHNlJTI2c3JjaENvbHVtbiUzRHNqJTI2c3JjaFdyZCUzRCVFQiVBNyU4OCVFQyU5RCVCQyVFQiVBNiVBQyVFQyVBNyU4MCVFQyU5RSVBNSVFRCU5NSU5OSUyNg==',
    NoticeTag.mileage,
    listed: false,
  );

  const NoticeBoard(
    this.path,
    this.tag, {
    this.requiresLogin = false,
    this.listed = true,
  });

  final String path;
  final NoticeTag tag;

  /// 포털 로그인 쿠키가 있어야 읽을 수 있는 게시판인지.
  final bool requiresLogin;

  /// 공지 목록(공지사항·홈 배너·검색·새 글 알림)에 넣는 게시판인지.
  final bool listed;
}

class NoticeException implements Exception {
  const NoticeException(this.message, {this.isNetwork = false});

  final String message;

  /// 타임아웃 등 통신 자체의 실패인지(명세: 네트워크 실패는 따로 구분).
  final bool isNetwork;

  @override
  String toString() => message;
}

/// 로그인이 필요한 게시판인데 로그인 정보가 없거나 만료된 경우.
class NoticeLoginRequiredException extends NoticeException {
  const NoticeLoginRequiredException() : super('로그인이 필요해요. 다시 로그인해 주세요.');
}

/// 첨부파일 하나(`a.file-download`).
class NoticeAttachment {
  const NoticeAttachment({required this.name, required this.url});

  final String name;

  /// 전체 다운로드 주소(`https://www.daejin.ac.kr` + href).
  final String url;
}

/// 공지 상세 페이지에서 뽑은 내용.
class NoticeDetail {
  const NoticeDetail({
    required this.title,
    required this.author,
    required this.date,
    required this.viewCount,
    required this.body,
    required this.attachments,
  });

  final String title;
  final String author;
  final String date;
  final int viewCount;

  /// 본문 글자. 문단은 줄바꿈으로, 표는 한 행씩 "칸 | 칸"으로 바꾼 것이다.
  final String body;

  final List<NoticeAttachment> attachments;
}

/// [NoticeService]의 공개 API. 화면은 이 타입으로 받아 테스트에서 가짜를 끼운다.
abstract class NoticeServiceBase {
  /// [forceRefresh]가 true면 캐시를 무시하고 새로 받는다.
  Future<List<NoticeItem>> fetchNotices(
    NoticeBoard board, {
    bool forceRefresh = false,
  });

  /// [detailPath]는 목록의 [NoticeItem.detailPath].
  Future<NoticeDetail> fetchDetail(String detailPath);

  /// 첨부파일을 받아 바이트 그대로 돌려준다. [url]은 [NoticeAttachment.url].
  /// 로그인이 필요한 게시판 글의 첨부면 로그인 쿠키를 함께 보낸다.
  Future<Uint8List> downloadAttachment(String url);
}

/// 학교 홈페이지(www.daejin.ac.kr)의 공지 목록과 상세를 가져온다.
///
/// 목록 페이지는 로그인이 필요 없지만 내부 인증 확인으로 리다이렉트를 4번
/// 거친다. 홉마다 받은 쿠키를 다음 요청에 실어야 하고, 그러지 않으면 같은 곳을
/// 맴돈다(명세). 셀렉터는 2026-10-31 실제 응답으로 확인했다.
///
/// 목록은 게시판별로 1시간 동안 기기에 저장해 두고 다시 요청하지 않는다. 상세는
/// 앱이 켜져 있는 동안만 기억한다. 실패한 결과는 저장하지 않는다.
class NoticeService implements NoticeServiceBase {
  /// [loginCookie]: 로그인 때 학교 홈페이지(www.daejin.ac.kr)가 준 쿠키를
  /// 모은 Cookie 헤더 값(`PortalLoginResult.homepageCookie`). 로그인이 필요한
  /// 게시판([NoticeBoard.requiresLogin])과 그 글 상세에만 실어 보낸다 — 지금
  /// 잘 되는 공개 게시판의 동작은 바꾸지 않기 위해서다.
  NoticeService({
    http.Client? client,
    DateTime Function()? now,
    String? loginCookie,
  }) : _client = client ?? http.Client(),
       _now = now ?? DateTime.now,
       _loginCookies = [
         for (final pair in (loginCookie ?? '').split(';'))
           if (pair.trim().isNotEmpty) pair.trim(),
       ];

  static const _base = 'https://www.daejin.ac.kr';
  static const _userAgent = kMobileUserAgent;
  static const cacheDuration = Duration(hours: 1);
  static const _prefsKeyPrefix = 'notice_list_';
  static const _maxRedirects = 10;

  static final Map<String, NoticeDetail> _detailCache = {};

  /// 로그인이 필요한 게시판에서 나온 글의 상세 경로. 상세를 열 때 이 경로만
  /// 로그인 쿠키를 싣는다.
  static final Set<String> _loginDetailPaths = {};

  /// 로그인이 필요한 게시판 글에 달린 첨부파일 주소.
  static final Set<String> _loginAttachmentUrls = {};

  /// 게시판 → 지금 받고 있는 목록. 홈의 알림 점과 배너가 거의 동시에 물어도
  /// 학교에는 한 번만 요청한다.
  static final Map<NoticeBoard, Future<List<NoticeItem>>> _inFlight = {};

  /// 게시판 → 방금 실패한 시각과 오류. [failureCooldown] 동안은 다시 묻지 않고
  /// 같은 오류로 끝낸다. 학교 서버가 멈춘 날 홈을 열면 게시판마다 세 번씩
  /// 물어보며 1분 넘게 기다렸다(2026-12-27 확인).
  static final Map<NoticeBoard, (DateTime, NoticeException)> _failures = {};
  static const failureCooldown = Duration(seconds: 30);

  /// 로그인 없이 받으면 오는 안내 문구(상태 코드는 200).
  static const _noPermissionText = '접근 권한이 없습니다';

  final http.Client _client;
  final DateTime Function() _now;
  final List<String> _loginCookies;

  /// 테스트에서 상세 캐시를 비우려고 쓴다.
  @visibleForTesting
  static void clearMemoryCache() {
    _detailCache.clear();
    _inFlight.clear();
    _failures.clear();
    _loginDetailPaths.clear();
    _loginAttachmentUrls.clear();
  }

  @override
  Future<List<NoticeItem>> fetchNotices(
    NoticeBoard board, {
    bool forceRefresh = false,
  }) async {
    final key = '$_prefsKeyPrefix${board.name}';
    if (!forceRefresh) {
      final cached = await _readStored(key, board);
      if (cached != null) return _remember(board, cached);
    }
    if (board.requiresLogin && _loginCookies.isEmpty) {
      throw const NoticeLoginRequiredException();
    }
    if (!forceRefresh) {
      final pending = _inFlight[board];
      if (pending != null) return pending;
      if (_failures[board] case (final at, final error)
          when _now().difference(at) < failureCooldown) {
        throw error;
      }
    }
    final request = _fetchList(board, key);
    _inFlight[board] = request;
    try {
      final items = await request;
      _failures.remove(board);
      return items;
    } on NoticeLoginRequiredException {
      rethrow; // 다시 로그인하면 바로 풀리므로 기억하지 않는다.
    } on NoticeException catch (e) {
      _failures[board] = (_now(), e);
      rethrow;
    } finally {
      if (identical(_inFlight[board], request)) _inFlight.remove(board);
    }
  }

  Future<List<NoticeItem>> _fetchList(NoticeBoard board, String key) async {
    final body = await _get(
      '$_base${board.path}',
      withLogin: board.requiresLogin,
    );
    if (board.requiresLogin && body.contains(_noPermissionText)) {
      throw const NoticeLoginRequiredException();
    }
    final items = parseList(body, board);
    // 빈 목록은 학교가 잠깐 빈 페이지를 준 것일 수 있어 저장하지 않는다.
    if (items.isNotEmpty) await _writeStored(key, items);
    return _remember(board, items);
  }

  List<NoticeItem> _remember(NoticeBoard board, List<NoticeItem> items) {
    if (board.requiresLogin) {
      _loginDetailPaths.addAll(items.map((n) => n.detailPath).nonNulls);
    }
    return items;
  }

  @override
  Future<NoticeDetail> fetchDetail(String detailPath) async {
    final cached = _detailCache[detailPath];
    if (cached != null) return cached;
    final withLogin = _loginDetailPaths.contains(detailPath);
    final body = await _get('$_base$detailPath', withLogin: withLogin);
    if (withLogin && body.contains(_noPermissionText)) {
      throw const NoticeLoginRequiredException();
    }
    final detail = parseDetail(body);
    if (withLogin) {
      _loginAttachmentUrls.addAll(detail.attachments.map((a) => a.url));
    }
    _detailCache[detailPath] = detail;
    return detail;
  }

  @override
  Future<Uint8List> downloadAttachment(String url) async {
    final withLogin = _loginAttachmentUrls.contains(url);
    final bytes = await _getBytes(url, withLogin: withLogin);
    // 권한이 없으면 파일 대신 상태 200의 짧은 안내 HTML이 온다.
    if (withLogin &&
        bytes.length < 20000 &&
        utf8.decode(bytes, allowMalformed: true).contains(_noPermissionText)) {
      throw const NoticeLoginRequiredException();
    }
    return bytes;
  }

  /// 명세의 목록 파싱 규칙. 마일리지 게시판은 제목에 "마일리지"가 없는 행
  /// (상단 고정 공지 등)을 버린다. 상단 고정(`tr.notice`)은 [NoticeItem.isRequired].
  @visibleForTesting
  static List<NoticeItem> parseList(String body, NoticeBoard board) {
    final rows = html_parser
        .parse(body)
        .querySelectorAll('table.board-table tbody tr');
    final items = <NoticeItem>[];
    for (final row in rows) {
      final link = row.querySelector('td.td-subject a');
      if (link == null) continue;
      final strong = link.querySelector('strong');
      final title = _collapse(
        strong != null
            ? strong.text
            : link.nodes.whereType<Text>().map((t) => t.text).join(),
      );
      if (title.isEmpty) continue;
      if (board == NoticeBoard.mileage && !title.contains('마일리지')) continue;

      String cell(String selector) =>
          _collapse(row.querySelector(selector)?.text ?? '');
      items.add(
        NoticeItem(
          title: title,
          author: cell('td.td-write'),
          date: cell('td.td-date'),
          viewCount:
              int.tryParse(cell('td.td-access').replaceAll(',', '')) ?? 0,
          tag: board.tag,
          isNew: link.querySelector('span.new') != null,
          isRequired: row.classes.contains('notice'),
          detailPath: link.attributes['href'],
          hasAttachment: row.querySelector('td.td-file p.file-y') != null,
        ),
      );
    }
    return items;
  }

  /// 상세 페이지: 제목 `h2.view-title`, 작성일·작성자·조회수 `div.view-util dl`,
  /// 본문 `div.view-con`, 첨부 `a.file-download`.
  @visibleForTesting
  static NoticeDetail parseDetail(String body) {
    final doc = html_parser.parse(body);
    final content = doc.querySelector('div.view-con');
    if (content == null) {
      throw const NoticeException('공지 내용을 찾지 못했어요');
    }
    String info(String cls) =>
        _collapse(doc.querySelector('div.view-util dl.$cls dd')?.text ?? '');
    return NoticeDetail(
      title: _collapse(doc.querySelector('h2.view-title')?.text ?? ''),
      author: info('writer'),
      date: info('write'),
      viewCount: int.tryParse(info('count').replaceAll(',', '')) ?? 0,
      body: _bodyText(content),
      attachments: [
        for (final a in doc.querySelectorAll('a.file-download'))
          if (a.attributes['href'] case final href?)
            NoticeAttachment(name: _collapse(a.text), url: '$_base$href'),
      ],
    );
  }

  static String _collapse(String s) =>
      s.replaceAll(' ', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  static const _blockTags = {
    'p', 'div', 'li', 'ul', 'ol', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', //
    'blockquote', 'pre',
  };

  /// 본문 HTML을 글자로 바꾼다. 문단은 줄바꿈, 표는 행마다 "칸 | 칸".
  /// 빈 줄은 하나까지만 남긴다.
  static String _bodyText(Element content) {
    final buf = StringBuffer();
    void walk(Node node) {
      if (node is Text) {
        buf.write(node.text);
        return;
      }
      if (node is! Element) return;
      final tag = node.localName;
      if (tag == 'script' || tag == 'style') return;
      if (tag == 'br') {
        buf.write('\n');
        return;
      }
      if (tag == 'table') {
        buf.write('\n');
        for (final tr in node.querySelectorAll('tr')) {
          final cells = tr.children
              .map((c) => _collapse(c.text))
              .where((t) => t.isNotEmpty);
          if (cells.isNotEmpty) buf.write('${cells.join(' | ')}\n');
        }
        buf.write('\n');
        return;
      }
      final block = _blockTags.contains(tag);
      if (block) buf.write('\n');
      if (tag == 'li') buf.write('• ');
      node.nodes.forEach(walk);
      if (block) buf.write('\n');
    }

    content.nodes.forEach(walk);
    final lines = <String>[];
    for (final raw in buf.toString().split('\n')) {
      final line = raw
          .replaceAll(' ', ' ')
          .replaceAll(RegExp(r'[ \t]+'), ' ')
          .trim();
      if (line.isEmpty && (lines.isEmpty || lines.last.isEmpty)) continue;
      lines.add(line);
    }
    while (lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }
    return lines.join('\n');
  }

  /// 첨부파일을 받아 바이트 그대로 돌려준다(xlsx처럼 글자가 아닌 파일용).
  /// [url]은 [NoticeAttachment.url] 같은 전체 주소.
  Future<Uint8List> downloadBytes(String url) => _getBytes(url);

  Future<String> _get(String url, {bool withLogin = false}) async => utf8
      .decode(await _getBytes(url, withLogin: withLogin), allowMalformed: true);

  /// GET을 보내고 리다이렉트를 직접 따라가며 홉마다 쿠키를 주고받는다.
  /// [withLogin]이면 처음부터 포털 로그인 쿠키를 www 서버용으로 넣고 시작한다.
  Future<Uint8List> _getBytes(String url, {bool withLogin = false}) async {
    final cookies = HostCookieJar();
    if (withLogin) cookies.store(Uri.parse(_base), _loginCookies);
    var uri = Uri.parse(url);
    for (var hop = 0; hop <= _maxRedirects; hop++) {
      final request = http.Request('GET', uri)
        ..followRedirects = false
        ..headers['User-Agent'] = _userAgent;
      final cookieHeader = cookies.headerFor(uri);
      if (cookieHeader.isNotEmpty) request.headers['Cookie'] = cookieHeader;

      final http.Response response;
      try {
        response = await sendWithTimeout(_client, request);
      } catch (e) {
        throw NoticeException('네트워크 오류: $e', isNetwork: true);
      }
      cookies.store(uri, response.headersSplitValues['set-cookie'] ?? const []);

      final location = response.headers['location'];
      if (response.statusCode >= 300 &&
          response.statusCode < 400 &&
          location != null) {
        uri = uri.resolve(location);
        continue;
      }
      if (response.statusCode != 200) {
        throw NoticeException('서버 오류 (${response.statusCode})');
      }
      return response.bodyBytes;
    }
    throw const NoticeException('리다이렉트가 너무 많아요');
  }

  Future<List<NoticeItem>?> _readStored(String key, NoticeBoard board) async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key);
      if (raw == null) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final savedAt = DateTime.parse(json['savedAt'] as String);
      if (_now().difference(savedAt) >= cacheDuration) return null;
      final stored = json['items'] as List<dynamic>;
      // 예전 버전이 저장해 둔 빈 목록은 없는 것으로 본다.
      if (stored.isEmpty) return null;
      return [
        for (final e in stored)
          NoticeItem(
            title: e['title'] as String,
            author: e['author'] as String,
            date: e['date'] as String,
            viewCount: e['viewCount'] as int,
            tag: board.tag,
            isNew: e['isNew'] as bool,
            isRequired: e['isRequired'] as bool,
            detailPath: e['detailPath'] as String?,
            hasAttachment: e['hasAttachment'] as bool,
          ),
      ];
    } catch (e) {
      // 저장된 값을 못 읽어도 서버에서 새로 받으면 되므로 조회를 막지 않는다.
      debugPrint('[Notice] 저장된 공지 읽기 실패: $e');
      return null;
    }
  }

  Future<void> _writeStored(String key, List<NoticeItem> items) async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        key,
        jsonEncode({
          'savedAt': _now().toIso8601String(),
          'items': [
            for (final n in items)
              {
                'title': n.title,
                'author': n.author,
                'date': n.date,
                'viewCount': n.viewCount,
                'isNew': n.isNew,
                'isRequired': n.isRequired,
                'detailPath': n.detailPath,
                'hasAttachment': n.hasAttachment,
              },
          ],
        }),
      );
    } catch (e) {
      debugPrint('[Notice] 공지 저장 실패: $e');
    }
  }
}
