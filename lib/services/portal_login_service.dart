import 'dart:convert';

import 'package:http/http.dart' as http;

import 'host_cookie_jar.dart';
import 'school_request_constants.dart';

/// `POST /subLogin/daejin/login.do` (+ 필요시 `GET /sugang/LinkPortal.jsp?dvd=P`
/// 2단계 폴백) 호출 결과.
///
/// 로그인 자체의 성공/실패와, 성공했을 때 이후 dreams2 계열 API 호출에 필요한
/// 쿠키 값들을 함께 담는다. 이 쿠키들을 앱 전역에 저장하는 세션 관리는 이
/// 서비스의 책임이 아니다 — 호출자가 반환값을 받아 필요에 맞게 쓴다.
class PortalLoginResult {
  const PortalLoginResult({
    required this.success,
    this.failReason,
    this.remainingAttempts,
    this.wmonid,
    this.jsessionId,
    this.userId2,
    this.passwordChangeOverdue = false,
    this.homepageCookie,
  });

  final bool success;

  /// null | "계정없음" | "비밀번호오류" | "계정잠김"
  final String? failReason;

  /// failReason이 "비밀번호오류"일 때만 값이 있을 수 있다.
  final int? remainingAttempts;

  final String? wmonid;
  final String? jsessionId;

  /// SSO uid. 1단계에서 못 찾으면 2단계 폴백으로 재시도한다. 그래도 못 찾았는데
  /// 1단계가 SSO 서버(nsso)까지 갔으면 null인 채로 로그인 성공으로 본다.
  final String? userId2;

  /// 비밀번호를 6개월 넘게 바꾸지 않은 계정이면 true.
  ///
  /// 학교 서버는 이 사실을 별도 값으로 주지 않고, 로그인 리다이렉트 중간에
  /// "6개월간 변경하지 않았습니다" 안내 페이지를 끼워 넣는 것으로만 드러낸다.
  /// 그래서 1단계 체인의 모든 홉 HTML에서 이 문구를 찾아 판단한다.
  final bool passwordChangeOverdue;

  /// 로그인 중 학교 홈페이지(www.daejin.ac.kr)가 준 쿠키만 모은 Cookie 헤더 값
  /// ("JSESSIONID=...; WMONID=..."). 로그인해야 보이는 홈페이지 게시판
  /// (종합강의시간표 공지)에 쓴다. [jsessionId]는 2단계 폴백에서 수강신청
  /// 서버(dreams2) 값으로 바뀔 수 있어 홈페이지에는 쓸 수 없다.
  final String? homepageCookie;
}

/// 네트워크 연결 실패 또는 서버 오류(5xx 등)로 로그인 요청 자체를 완료하지
/// 못한 경우. "로그인은 됐지만 계정없음/비밀번호오류"와는 다른 종류의 실패라서
/// [PortalLoginResult]로 뭉치지 않고 별도 예외로 던진다.
class PortalLoginException implements Exception {
  const PortalLoginException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 리다이렉트 체인 전체를 수동으로 따라간 뒤의 결과.
/// 모든 홉의 Set-Cookie / Location을 순서대로 모아서 보관한다.
class _RedirectChainResult {
  const _RedirectChainResult({
    required this.setCookies,
    required this.locations,
    required this.finalBody,
    required this.finalStatusCode,
    required this.finalUrl,
    required this.passedPasswordNotice,
    required this.reachedSso,
  });

  final List<String> setCookies;
  final List<String> locations;
  final String finalBody;
  final int finalStatusCode;

  /// 체인의 마지막 요청 주소(리다이렉트를 다 따라간 뒤 도착한 곳).
  final Uri finalUrl;

  /// 체인 중 어느 홉의 HTML에든 비밀번호 6개월 미변경 안내 문구가 있었는지.
  final bool passedPasswordNotice;

  /// 체인이 학교 SSO 서버(nsso)를 거쳤는지. 로그인 실패나 점검 안내는 그 자리에서
  /// 끝나고, 로그인이 됐을 때만 SSO로 넘어간다.
  final bool reachedSso;
}

/// [PortalLoginService]의 공개 API. 화면/팩토리는 이 인터페이스 타입으로
/// 서비스를 주고받는다.
abstract class PortalLoginServiceBase {
  Future<PortalLoginResult> login({
    required String userId,
    required String userPwd,
  });
}

/// 대진대 포털 로그인(1단계 `login.do`, 필요시 2단계 `LinkPortal.jsp` 폴백)을
/// 호출한다.
class PortalLoginService implements PortalLoginServiceBase {
  static const _loginUrl = 'https://www.daejin.ac.kr/subLogin/daejin/login.do';
  static final _homepage = Uri.parse('https://www.daejin.ac.kr/');
  static const _fallbackUrl =
      'https://dreams2.daejin.ac.kr/sugang/LinkPortal.jsp?dvd=P';
  static const _userAgent = kMobileUserAgent;

  // 로그인 실패(계정없음 등)는 리다이렉트 1홉으로 끝나지만, 실제 로그인 성공
  // 시 SSO/세션 설정 과정에서 홉이 더 늘어날 수 있어 여유를 둔다.
  static const _maxRedirects = 20;

  static final _wmonidPattern = RegExp(r'WMONID=(.*?);');
  static final _jsessionIdPattern = RegExp(r'JSESSIONID=(.*?);');
  static final _uidPattern = RegExp(r'uid%3D(.+?)(?:%26|&|$)');
  static final _userIdCookiePattern = RegExp(r'^userId=([^;]*)');
  static final _remainingAttemptsPattern = RegExp(r'(\d+)회\s*더\s*잘못입력');
  // 명세서의 안내 문구는 "6개월간 변경하지 않았습니다"인데, 실제 페이지
  // 문구는 아직 실기기로 확인하지 못했다. 띄어쓰기나 "비밀번호를" 같은 말이
  // 끼어도 찾히도록 조금 느슨하게 맞춘다.
  static final _passwordNoticePattern = RegExp(
    r'6\s*개월\s*(?:간|동안)?\s*(?:비밀번호를?\s*)?변경\s*하지\s*않',
  );
  // 잠긴 계정의 실제 안내 문구는 확인하지 못해 느슨하게 맞춘다. 비밀번호 오류
  // 문구의 "계정이 잠깁니다"(아직 안 잠김)는 맞지 않아야 한다.
  static final _lockedPattern = RegExp(r'계정[이은]?\s*잠(?:겼|겨|김|긴)');
  static const _ssoHost = 'nsso.daejin.ac.kr';
  static final _metaRefreshPattern = RegExp(
    r'''<meta[^>]+http-equiv=["']?refresh["']?[^>]+content=["']?\d+\s*;\s*url=([^"'>]+)["']?''',
    caseSensitive: false,
  );

  /// `<meta http-equiv="refresh" content="0;url=...">` 형태의 클라이언트
  /// 사이드 리다이렉트에서 URL만 뽑는다. 없으면 null.
  String? _extractMetaRefreshUrl(String body) {
    final match = _metaRefreshPattern.firstMatch(body);
    return match?.group(1)?.trim();
  }

  /// 로그인 시도마다 쿠키 저장소를 격리하기 위해 매 [login] 호출마다 새
  /// [http.Client]를 만든다. 테스트에서는 이 팩토리를 교체해 MockClient를
  /// 주입한다.
  final http.Client Function() _clientFactory;

  PortalLoginService({http.Client Function()? clientFactory})
    : _clientFactory = clientFactory ?? http.Client.new;

  @override
  Future<PortalLoginResult> login({
    required String userId,
    required String userPwd,
  }) async {
    final client = _clientFactory();
    // 1단계와 2단계(폴백)는 같은 로그인 시도이므로 같은 쿠키 저장소를
    // 공유해야 한다 — client 인스턴스뿐 아니라 수집한 쿠키 맵도 함께 넘긴다.
    final cookieJar = <String, String>{};
    // 위 [cookieJar]는 이름만으로 담아 서버별 쿠키가 서로 덮어쓴다. 홈페이지
    // 쿠키를 따로 꺼내려고 서버별로도 같이 담는다.
    final hostJar = HostCookieJar();
    String? homepageCookie() {
      final header = hostJar.headerFor(_homepage);
      return header.isEmpty ? null : header;
    }

    try {
      final (result: step1, :reachedSso) = await _step1(
        client,
        cookieJar,
        hostJar,
        userId,
        userPwd,
      );
      if (step1.failReason != null) {
        return step1;
      }
      if (step1.userId2 != null) {
        return PortalLoginResult(
          success: true,
          wmonid: step1.wmonid,
          jsessionId: step1.jsessionId,
          userId2: step1.userId2,
          passwordChangeOverdue: step1.passwordChangeOverdue,
          homepageCookie: homepageCookie(),
        );
      }
      final fallbackUid = await _step2Fallback(client, cookieJar, hostJar);
      // 실패 문구가 없다는 것만으로는 성공이 아니다. 점검 안내나 404도 그렇게
      // 보인다. uid도 없고 SSO로 넘어간 적도 없으면 로그인됐다는 근거가 없으므로
      // 서버 오류로 처리한다(비밀번호를 저장하거나 지우지 않는다).
      final hasUid = fallbackUid != null && fallbackUid.isNotEmpty;
      if (!hasUid && !reachedSso) {
        throw const PortalLoginException('로그인 결과를 확인할 수 없는 응답');
      }
      // 2단계 폴백(LinkPortal.jsp)은 www.daejin.ac.kr이 아니라
      // dreams2.daejin.ac.kr(+ nsso.daejin.ac.kr SSO 리다이렉트)을 거치는데,
      // 이 흐름에서 dreams2 쪽이 1단계와는 다른 자체 JSESSIONID/WMONID를
      // 새로 내려주는 사례가 실기기에서 확인됐다. 1단계 값을 그대로 쓰면
      // 이후 dreams2 계열 API 호출(개설과목 조회 등)이 전부 인증 안 된
      // 요청으로 취급돼 일반 랜딩 페이지로 리다이렉트되는 버그로 이어졌다.
      // cookieJar는 1단계+2단계 전체 리다이렉트 체인에 걸쳐 계속 갱신된
      // 값이므로, 여기서 다시 읽어 최신 값을 우선한다.
      return PortalLoginResult(
        success: true,
        wmonid: cookieJar['WMONID'] ?? step1.wmonid,
        jsessionId: cookieJar['JSESSIONID'] ?? step1.jsessionId,
        userId2: hasUid ? fallbackUid : null,
        passwordChangeOverdue: step1.passwordChangeOverdue,
        homepageCookie: homepageCookie(),
      );
    } on PortalLoginException {
      rethrow;
    } catch (e) {
      throw PortalLoginException('네트워크 오류: $e');
    } finally {
      client.close();
    }
  }

  Future<({PortalLoginResult result, bool reachedSso})> _step1(
    http.Client client,
    Map<String, String> cookieJar,
    HostCookieJar hostJar,
    String userId,
    String userPwd,
  ) async {
    // http 패키지에 Map을 넘기면 모든 필드가 자동으로 URL 인코딩되므로
    // "userId/userPwd만 인코딩, 나머지는 빈 문자열 그대로" 규칙을 지킬 수
    // 없다. 바디 문자열을 직접 조립한다.
    final body =
        'layout='
        '&pwdCrtfcNo='
        '&pwdInputExcessYn='
        '&userId2='
        '&userId=${Uri.encodeQueryComponent(userId)}'
        '&userPwd=${Uri.encodeQueryComponent(userPwd)}';

    final request = http.Request('POST', Uri.parse(_loginUrl))
      ..headers['Content-Type'] =
          'application/x-www-form-urlencoded;charset=UTF-8'
      ..headers['User-Agent'] = _userAgent
      ..body = body;

    final chain = await _followRedirects(client, cookieJar, hostJar, request);

    final wmonid = _firstMatch(_wmonidPattern, chain.setCookies);
    final jsessionId = _firstMatch(_jsessionIdPattern, chain.setCookies);
    final userId2 = _extractUidFromLocations(chain.locations);

    // 로그인 성공 시에도 nsso.daejin.ac.kr의 SSO 리다이렉트가 자체 라우팅
    // 문제로 404를 내는 경우가 실제로 확인됐다(pmi-issue 티켓까지는 정상
    // 발급됨). 그래서 최종 상태코드로 성공/실패를 단정하지 않고 본문의 실패
    // 문구를 먼저 본다. 5xx(실제 서버 장애)만 별도로 처리. 실패 문구가 없을 때
    // 정말 로그인됐는지는 [login]이 uid와 SSO 이동 여부로 확인한다.
    if (chain.finalStatusCode >= 500) {
      throw PortalLoginException('서버 오류 (${chain.finalStatusCode})');
    }

    ({PortalLoginResult result, bool reachedSso}) failed(
      String reason, {
      int? remainingAttempts,
    }) => (
      result: PortalLoginResult(
        success: false,
        failReason: reason,
        remainingAttempts: remainingAttempts,
        wmonid: wmonid,
        jsessionId: jsessionId,
        userId2: userId2,
      ),
      reachedSso: chain.reachedSso,
    );

    if (chain.finalBody.contains('회원정보이(가) 존재 하지 않습니다')) {
      return failed('계정없음');
    }
    if (chain.finalBody.contains('입력하신 계정정보가 올바르지 않습니다')) {
      final remainingText = _remainingAttemptsPattern
          .firstMatch(chain.finalBody)
          ?.group(1);
      return failed(
        '비밀번호오류',
        remainingAttempts: remainingText == null
            ? null
            : int.tryParse(remainingText),
      );
    }
    if (userId2 == null &&
        !chain.reachedSso &&
        _lockedPattern.hasMatch(chain.finalBody)) {
      return failed('계정잠김');
    }

    return (
      result: PortalLoginResult(
        success: true,
        wmonid: wmonid,
        jsessionId: jsessionId,
        userId2: userId2,
        passwordChangeOverdue: chain.passedPasswordNotice,
      ),
      reachedSso: chain.reachedSso,
    );
  }

  Future<String?> _step2Fallback(
    http.Client client,
    Map<String, String> cookieJar,
    HostCookieJar hostJar,
  ) async {
    final request = http.Request('GET', Uri.parse(_fallbackUrl))
      ..headers['Referer'] = 'https://www.daejin.ac.kr/'
      ..headers['User-Agent'] = _userAgent;

    final chain = await _followRedirects(client, cookieJar, hostJar, request);

    // "마지막 매치"를 채택해야 하므로 전부 순회하며 덮어쓴다.
    String? userId2;
    for (final cookie in chain.setCookies) {
      final match = _userIdCookiePattern.firstMatch(cookie);
      if (match != null) {
        userId2 = match.group(1);
      }
    }
    return userId2;
  }

  String? _extractUidFromLocations(List<String> locations) {
    for (final location in locations) {
      if (location.contains('uid%253D')) {
        final decoded = Uri.decodeFull(location);
        final match = _uidPattern.firstMatch(decoded);
        if (match != null) return match.group(1);
      } else if (location.contains('uid%3D')) {
        final match = _uidPattern.firstMatch(location);
        if (match != null) return match.group(1);
      }
    }
    return null;
  }

  String? _firstMatch(RegExp pattern, List<String> values) {
    for (final value in values) {
      final match = pattern.firstMatch(value);
      if (match != null) return match.group(1);
    }
    return null;
  }

  /// [initialRequest]를 보내고, 3xx + `Location`이면 그 주소로 다음 요청을
  /// 직접 만들어 보내는 방식으로 리다이렉트 체인을 수동으로 전부 따라간다.
  /// `http.Request.followRedirects`를 꺼서 고수준 `http.post`/`http.get`이
  /// 자동으로 리다이렉트를 따라가며 중간 홉의 헤더를 감춰버리는 걸 막는다.
  /// 모든 홉의 Set-Cookie/Location을 순서대로 모아서 반환한다.
  Future<_RedirectChainResult> _followRedirects(
    http.Client client,
    Map<String, String> cookieJar,
    HostCookieJar hostJar,
    http.Request initialRequest,
  ) async {
    final setCookies = <String>[];
    final locations = <String>[];
    var passedPasswordNotice = false;
    var reachedSso = false;

    var request = initialRequest;
    for (var hop = 0; hop < _maxRedirects; hop++) {
      request.followRedirects = false;
      if (request.url.host == _ssoHost) reachedSso = true;
      if (cookieJar.isNotEmpty) {
        request.headers['Cookie'] = cookieJar.entries
            .map((e) => '${e.key}=${e.value}')
            .join('; ');
      }

      final http.Response response;
      try {
        final streamedResponse = await client
            .send(request)
            .timeout(const Duration(seconds: 15));
        response = await http.Response.fromStream(streamedResponse);
      } catch (e) {
        throw PortalLoginException('네트워크 오류: $e');
      }

      final hopSetCookies =
          response.headersSplitValues['set-cookie'] ?? const <String>[];
      setCookies.addAll(hopSetCookies);
      hostJar.store(request.url, hopSetCookies);
      for (final cookie in hopSetCookies) {
        final pair = cookie.split(';').first;
        final eq = pair.indexOf('=');
        if (eq > 0) {
          cookieJar[pair.substring(0, eq).trim()] = pair
              .substring(eq + 1)
              .trim();
        }
      }

      final location = response.headers['location'];
      if (location != null) locations.add(location);

      final isRedirect =
          response.statusCode >= 300 &&
          response.statusCode < 400 &&
          location != null;

      final body = utf8.decode(response.bodyBytes, allowMalformed: true);
      if (_passwordNoticePattern.hasMatch(body)) passedPasswordNotice = true;
      // HTTP 3xx가 아니라 <meta http-equiv="refresh" ...>로 클라이언트 쪽
      // 리다이렉트를 지시하는 응답이 실기기에서 확인됨(200으로 응답하면서
      // "대진대학교" 안내 페이지 + gopage.jsp로의 메타 리다이렉트). 이걸 안
      // 따라가면 세션 수립이 끝나기 전에 체인을 끝낸 걸로 착각해서, 이후
      // dreams2 API 호출이 전부 미인증 취급을 받는 버그로 이어졌다.
      final metaRefreshUrl = isRedirect ? null : _extractMetaRefreshUrl(body);

      if (!isRedirect && metaRefreshUrl == null) {
        return _RedirectChainResult(
          setCookies: setCookies,
          locations: locations,
          finalBody: body,
          finalStatusCode: response.statusCode,
          finalUrl: request.url,
          passedPasswordNotice: passedPasswordNotice,
          reachedSso: reachedSso,
        );
      }

      final nextLocation = location ?? metaRefreshUrl!;
      if (metaRefreshUrl != null) {
        locations.add(metaRefreshUrl);
      }

      final locationUri = Uri.parse(nextLocation);
      final nextUri = locationUri.hasScheme
          ? locationUri
          : request.url.resolve(nextLocation);
      // 307/308만 원래 메서드를 유지하고, 그 외(3xx 전환 또는 메타
      // 리다이렉트)는 GET으로 전환한다 (POST 로그인 요청 뒤 이어지는
      // 리다이렉트는 보통 GET 페이지다).
      final nextMethod =
          (response.statusCode == 307 || response.statusCode == 308)
          ? request.method
          : 'GET';
      final nextRequest = http.Request(nextMethod, nextUri)
        ..headers['User-Agent'] = _userAgent;
      final referer = request.headers['Referer'];
      if (referer != null) {
        nextRequest.headers['Referer'] = referer;
      }
      request = nextRequest;
    }

    throw const PortalLoginException('리다이렉트 횟수를 초과했습니다.');
  }
}
