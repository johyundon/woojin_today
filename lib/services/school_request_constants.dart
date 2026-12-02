// 학교 서버에 보내는 요청에 여러 서비스가 똑같이 쓰는 고정값.

/// 모바일 브라우저처럼 보이게 보내는 User-Agent. 학교 페이지는 모바일 UA를
/// 기준으로 응답한다(PC UA가 필요한 곳은 twin_client.dart가 따로 갖고 있다).
const kMobileUserAgent =
    'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/128.0.0.0 Mobile Safari/537.36';

/// dreams2 수강신청 쪽 SUGANG_FULL_COOKIE 패턴(패턴 F)의 고정 상수 쿠키 필드.
/// 개설과목·내 시간표·강의계획서 조회가 세션 쿠키 앞에 붙여 보낸다.
const kDreams2FixedCookieFields =
    'nm=8p13%2B7QRPNTh19POT6%2FJPw%3D%3D; '
    'userFlag=M0KvE%2FndjQ2bDxDXFBSM6A%3D%3D; '
    'userMjCd=AFkB9N2kRhFOtBPWa6nzxg%3D%3D; '
    'resd1=kffK4oSHCEBxASZ5sQOZeQ%3D%3D; '
    'resd2=KOXkLxIFhOL33Ka%2BYe1Yrw%3D%3D; '
    'orgCd=ZjzT1v9Ax6ybAbmfZIWOsA%3D%3D; '
    'seq=b%2B3V6U777TAsKzSC6a5IAA%3D%3D; '
    'wkkdCd=AFkB9N2kRhFOtBPWa6nzxg%3D%3D; '
    'passwd=AFkB9N2kRhFOtBPWa6nzxg%3D%3D; '
    'cookWebUser=btH3g7sAv6imoh3YAJBUEA%3D%3D';

/// T-WIN 조회(졸업학점·내 정보)에 붙이는 고정 기관 코드 쿠키.
const kTwinOrgCd = 'orgCd=ZjzT1v9Ax6ybAbmfZIWOsA%3D%3D';
