import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/screen_view_observer.dart';
import '../theme/app_colors.dart';
import '../widgets/pressable.dart';

/// 약관 상세/전체보기 화면 (Figma node 6:5).
/// "이용약관 동의" 화면의 두 "보기" 링크(이용약관 / 개인정보 처리방침)가
/// 공통으로 사용하는 화면이라 title/body를 파라미터로 받는다.
class TermsDetailScreen extends StatelessWidget {
  const TermsDetailScreen({
    super.key,
    required this.title,
    required this.body,
    this.agreedAt,
    this.showPrivacyLink = false,
  });

  final String title;
  final String body;
  final String? agreedAt;

  /// 글 위쪽에 "개인정보 처리방침 보기"를 둘지. MY → 이용약관에서만 켠다
  /// (동의한 뒤에도 처리방침을 다시 볼 수 있게, 사용자 결정 2026-12-01). 약관
  /// 동의 화면에는 처리방침 "보기"가 따로 있어 끈다.
  final bool showPrivacyLink;

  static const String termsOfServiceBody = r'''
제1조 (목적)
본 약관은 "우진이의 하루" 애플리케이션(이하 "본 앱")의 개발자(이하 "운영자")가 제공하는 서비스의 이용조건 및 절차, 이용자와 운영자의 권리·의무·책임사항, 기타 필요한 사항을 규정함을 목적으로 합니다.

제2조 (용어의 정의)
본 약관에서 사용하는 용어의 정의는 다음과 같습니다.
1. "본 앱": 운영자가 개발·배포하는 iOS·안드로이드 애플리케이션 "우진이의 하루"를 말합니다.
2. "서비스": 운영자가 본 앱을 통해 이용자에게 제공하는 대진대학교 학사 관련 정보 연동 조회, 시간표 관리, 캘린더 알림 등 일체의 기능을 말합니다.
3. "이용자": 본 약관에 동의하고 본 앱을 다운로드하여 서비스를 이용하는 자를 말합니다.
4. "대진대학교 시스템": 대진대학교가 운영하는 dreams2.daejin.ac.kr, www.daejin.ac.kr, together.daejin.ac.kr, nsso.daejin.ac.kr 등 공식 웹 시스템을 말합니다.

제3조 (약관의 효력 및 변경)
1. 본 약관은 본 앱을 다운로드하여 최초 실행 시 이용자가 동의한 시점부터 효력이 발생합니다.
2. 운영자는 「약관의 규제에 관한 법률」, 「전기통신사업법」 등 관련 법령을 위배하지 않는 범위에서 본 약관을 개정할 수 있습니다.
3. 약관을 개정하는 경우 운영자는 개정 사유와 적용 일자를 명시하여 적용 일자 7일 전부터(이용자에게 불리하거나 중대한 변경의 경우 30일 전부터) 앱 내 공지사항 및 앱 실행 화면을 통해 공지합니다.
4. 이용자는 개정된 약관에 동의하지 않을 권리가 있으며, 이 경우 본 앱의 이용을 중단하고 앱을 삭제할 수 있습니다. 개정 약관 시행일 이후에도 서비스를 계속 이용하는 경우에는 개정 약관에 동의한 것으로 봅니다.

제4조 (약관 외 준칙)
본 약관에서 규정하지 않은 사항에 대하여는 「약관의 규제에 관한 법률」, 「개인정보 보호법」, 「정보통신망 이용촉진 및 정보보호 등에 관한 법률」, 「전기통신사업법」 등 관련 법령 및 상관례에 따릅니다.

제5조 (서비스의 내용)
1. 운영자가 본 앱을 통해 제공하는 서비스는 다음 각 호와 같습니다.
  • 대진대학교 시스템에 대한 이용자 본인의 로그인 및 세션 유지 지원
  • 대진대학교 개인 신상정보(이름·학과·학년) 조회 화면 제공
  • 시간표 조회·저장 및 관리
  • 학사일정, 학식 메뉴, 공지사항 조회
  • T-WIN(together.daejin.ac.kr) 등수·마일리지 조회
  • 졸업학점 및 강의계획서 조회
  • 캠퍼스 지도 및 날씨 조회
  • 학번 찾기 기능
  • 캘린더 일정 및 학사일정 알림
2. 운영자는 서비스의 내용, 이용 방법, 이용 시간 등을 변경할 수 있으며, 변경 시 사전 공지합니다. 다만, 이용자에게 불리하지 않은 경미한 변경(오류 수정, UI 개선 등)의 경우 사후 공지할 수 있습니다.

제6조 (서비스 이용료)
본 앱의 서비스는 원칙적으로 무료로 제공됩니다. 다만, 서비스 이용을 위한 데이터 통신 요금 및 기기 사용에 따르는 비용은 이용자가 부담합니다. 향후 유료 서비스를 도입하는 경우 사전에 이용자에게 고지하고 별도의 동의를 받습니다.

제7조 (이용계약의 성립 및 이용 자격)
1. 이용계약은 이용자가 본 앱을 설치하고 본 약관 및 개인정보 처리방침에 동의한 후 본 앱을 실행함으로써 성립합니다.
2. 본 앱은 대진대학교 재학생·휴학생·졸업생 등 대진대학교 시스템 접근 권한을 가진 자를 이용 대상으로 합니다.
3. 본 앱은 14세 미만 아동을 대상으로 하지 않으며, 14세 미만 아동은 본 앱을 이용할 수 없습니다.

제8조 (대진대학교와의 관계 — 중요 고지)
본 앱은 대진대학교와 무관한 개인 개발자의 서드파티(제3자) 애플리케이션입니다.
1. 운영자는 대진대학교, 대진대학교 학사지원팀, 그 밖의 대진대학교 산하 어떠한 조직과도 공식적인 관계(고용, 위탁, 제휴, 후원 등)를 맺고 있지 않습니다.
2. 본 앱은 대진대학교의 공식 앱이 아니며, 대진대학교로부터 승인·인증·검수받은 앱도 아닙니다.
3. 본 앱은 대진대학교가 공개한 웹 시스템에 이용자 본인의 계정 정보로 이용자를 대신하여 접속·조회를 수행하는 클라이언트일 뿐이며, 대진대학교 시스템의 데이터 정확성·최신성·가용성에 대해서는 대진대학교가 제공하는 원본 정보를 우선하여야 합니다.
4. 대진대학교가 시스템 정책, 로그인 절차, HTML 구조 등을 변경할 경우 본 앱의 일부 또는 전부 기능이 예고 없이 중단될 수 있습니다.
5. 대진대학교 시스템 이용 자체에 관한 문의(학번·비밀번호 재발급, 수강 관련 이의제기, 학사 문의 등)는 대진대학교 해당 부서에 직접 문의하셔야 합니다.

제9조 (이용자의 계정 관리 책임)
1. 이용자는 본 앱을 통해 입력하는 대진대학교 학번 및 비밀번호를 이용자 본인의 책임하에 관리해야 합니다.
2. 이용자는 본인의 학번·비밀번호를 제3자에게 알려주거나 제3자가 본 앱을 이용하도록 해서는 안 됩니다.
3. 이용자 본인의 부주의(기기 분실, 잠금 미설정, 타인에게 기기 대여 등)로 인하여 학번·비밀번호가 유출되거나 제3자가 대진대학교 시스템에 접근하여 발생한 손해에 대하여 운영자는 책임을 지지 않습니다.
4. 이용자는 본 앱에 로그인된 상태에서 기기를 분실하거나 다른 사람에게 양도하는 경우, 즉시 본 앱에서 로그아웃하거나 앱을 삭제하여야 합니다.

제10조 (이용자의 의무 및 금지행위)
이용자는 본 앱 이용 시 다음 각 호의 행위를 하여서는 안 됩니다.
1. 타인의 학번·비밀번호를 도용하여 대진대학교 시스템에 접속하는 행위
2. 본 앱을 리버스 엔지니어링, 디컴파일, 디스어셈블하거나 소스코드를 추출·변경하는 행위(관련 법령에서 허용하는 범위는 제외)
3. 본 앱을 이용하여 대진대학교 시스템에 비정상적인 부하를 발생시키거나 서비스 운영을 방해하는 행위
4. 본 앱을 자동화 도구(매크로, 봇 등)와 결합하여 대진대학교의 이용약관·정책이 금지하는 행위를 수행하는 행위
5. 본 앱을 상업적 목적으로 이용하거나 제3자에게 유상·무상으로 제공·판매하는 행위
6. 본 앱을 통해 취득한 타인의 정보를 무단으로 수집·저장·공개·배포하는 행위
7. 대한민국 법령 및 공공질서에 위배되는 행위
8. 기타 운영자가 본 앱의 정상적인 운영을 위해 합리적으로 금지한 행위

제11조 (대진대학교 시스템 이용 관련 유의사항)
1. 본 앱을 이용한 대진대학교 시스템 접속·조회 행위는 이용자 본인의 계정 및 권한으로 이루어지며, 그 결과에 대한 책임은 이용자 본인에게 있습니다.
2. 이용자는 대진대학교의 이용약관, 학사 규정, 정보통신망 이용 정책 등을 준수해야 하며, 이를 위반한 행위(과도한 접속, 자동화된 반복 요청 등)로 인해 발생하는 학사상·법적 불이익에 대하여 운영자는 책임을 지지 않습니다.
3. 이용자가 본 앱을 대진대학교의 이용약관에 반하는 방식으로 사용하는 경우 이용자 본인이 법적 책임을 부담할 수 있음을 유의하시기 바랍니다.

제12조 (서비스의 중단·변경)
1. 운영자는 다음 각 호의 사유가 발생한 경우 서비스의 전부 또는 일부 제공을 중단하거나 변경할 수 있습니다.
  • 대진대학교 시스템의 정책·구조 변경으로 본 앱이 정상 동작하지 않는 경우
  • 대진대학교 시스템의 장애, 점검, 통신 두절, 서버 장애 등이 발생한 경우
  • 모바일 운영체제 또는 앱 마켓의 정책 변경 등 외부 환경 변화가 있는 경우
  • 운영자의 사정(개발 중단, 유지보수 종료 등)으로 서비스 제공이 곤란한 경우
2. 운영자는 서비스 중단·변경으로 인해 이용자에게 발생한 손해에 대하여 책임을 지지 않습니다.

제13조 (지식재산권)
1. 본 앱과 관련된 저작권, 상표권, 특허권, 기타 지식재산권은 운영자에게 귀속됩니다. 다만, 본 앱이 조회·표시하는 대진대학교 관련 정보(공지사항, 학사일정, 학식 메뉴 등)의 지식재산권은 대진대학교에 귀속됩니다.
2. 이용자는 운영자의 사전 서면 동의 없이 본 앱과 그 구성요소를 복제, 배포, 전송, 출판, 판매, 대여, 2차 저작 등에 이용하거나 제3자에게 이용하게 하여서는 안 됩니다.

제14조 (이용계약의 해지)
1. 이용자는 언제든지 본 앱을 삭제하는 방법으로 이용계약을 해지할 수 있습니다.
2. 이용자가 제10조의 금지행위를 하거나 본 약관을 위반하는 경우, 운영자는 사전 통지 없이 서비스 이용을 제한하거나 이용자의 접속을 차단하는 등의 조치를 취할 수 있습니다.
3. 이용계약 해지 시 사용자 기기 내 저장된 개인정보의 처리는 개인정보 처리방침에 따릅니다.

제15조 (면책조항)
1. 다음 각 호의 사유로 인해 이용자에게 발생한 손해에 대하여, 운영자의 고의 또는 중대한 과실이 없는 한 운영자는 책임을 지지 않습니다.
  • 대진대학교 시스템의 장애, 정책 변경, 데이터 오류로 인한 정보 부정확·누락·지연
  • 대진대학교 시스템의 로그인 실패, 세션 만료, 인증 오류
  • 이용자의 학번·비밀번호 유출로 인한 대진대학교 시스템 관련 손해
  • 이용자의 기기 환경(OS 버전, 배터리 절약 설정, 네트워크 상태, 저장 공간 부족 등)에 따른 서비스 오작동
  • 알림 지연·누락으로 인한 학사일정 미확인 등의 손해
  • 천재지변, 전쟁, 통신 두절, 정전, 해킹 등 불가항력적 사유
2. 본 앱은 대진대학교의 공식 앱이 아니므로, 본 앱이 표시하는 학사 정보의 내용에 대해 최종적으로는 대진대학교 공식 채널을 통해 재확인할 책임이 이용자에게 있습니다. 본 앱이 표시하는 정보만을 신뢰하여 발생한 학사상 불이익(수강 오인, 일정 오인 등)에 대하여 운영자는 책임을 지지 않습니다.

제16조 (개인정보의 보호)
운영자는 관련 법령이 정하는 바에 따라 이용자의 개인정보를 보호하기 위해 노력합니다. 개인정보의 처리 및 보호에 관한 자세한 사항은 별도의 "개인정보 처리방침"에 따릅니다.

제17조 (연락처)
본 약관 및 서비스에 관한 문의는 아래 연락처로 하여 주시기 바랍니다.
  • 운영자: 홍준표
  • 이메일: woojinsday.official@gmail.com
''';

  static const String privacyPolicyBody = r'''
본 개인정보 처리방침은 "우진이의 하루"(이하 "본 앱")가 개인정보를 어떻게 처리하는지 안내합니다. 본 앱의 개발자(이하 "운영자")는 「개인정보 보호법」 제30조에 따라 다음과 같이 개인정보 처리방침을 수립·공개합니다.

제1조 (개인정보의 처리 목적)
본 앱은 다음 목적을 위하여 개인정보를 처리합니다. 목적이 변경되는 경우 관련 법령에 따라 필요한 조치를 이행합니다.
1. 대진대학교 시스템(dreams2.daejin.ac.kr, www.daejin.ac.kr, together.daejin.ac.kr, nsso.daejin.ac.kr) 로그인 및 세션 유지
2. 시간표, 학사일정, 공지사항, 성적·학과 등수, 졸업학점, 마일리지 등의 조회와 학번 찾기
3. 일정·강의·새 공지 알림
4. 캠퍼스 지도에서 현재 위치 표시 및 길 안내
5. 지도교수 상담 신청 및 상담 현황 조회
6. Google Firebase Analytics를 이용한 앱 사용 통계 분석

제2조 (처리하는 개인정보의 항목)
1. 이용자가 입력하는 정보
  • 로그인: 학번, 비밀번호
  • 학번 찾기(선택): 이름, 생년월일, 휴대폰 번호
• 상담 신청(선택): 전화번호, 이메일, 상담 내용, 상담 방식, 상담받을 교수, 방문 상담 날짜·시간
2. 대진대학교 시스템에서 조회하는 정보
  • 이름, 학과, 학년
  • 수강 과목과 시간표, 성적·평점·학과 등수, 이수·졸업학점, 마일리지 등 이용자가 조회한 학사 정보
• 지도교수, 상담 인정 횟수, 상담 신청 이력, 신청한 상담 내용과 교수의 답변
  • 로그인 유지를 위한 쿠키와 세션 식별값
3. 앱을 이용하면서 생성되는 정보
  • 저장한 시간표, 캘린더 일정, 알림 설정, 공지 읽음 기록, 지도에서 최근 찾은 장소, 메뉴를 연 횟수
4. 위치 정보(선택)
  • 이용자가 위치 권한을 허용한 경우 캠퍼스 지도에서 사용하는 기기의 현재 위치. 정밀한 위치가 포함될 수 있습니다.
5. Firebase Analytics가 자동으로 수집하는 정보
  • 앱 인스턴스 ID, 광고 식별자를 사용할 수 없는 경우의 공급업체 식별자
  • 앱 실행·세션·화면 이용 등 앱 사용 기록
  • 기기 모델, 운영체제, 언어, 앱 버전 등 기기·앱 정보
  • IP 주소를 바탕으로 추정한 대략적인 위치
본 앱은 학번, 이름, 성적을 Firebase Analytics의 사용자 ID나 사용자 지정 이벤트로 보내지 않습니다. 본 앱에는 광고를 표시하는 기능이 없습니다.

제3조 (개인정보의 저장, 보유 및 삭제)
운영자는 이용자의 학사 정보를 보관하는 자체 서버를 운영하지 않습니다.
1. 학번·비밀번호: 자동 로그인을 켠 경우에만 기기의 보안 저장소에 저장하며, 로그아웃할 때 삭제합니다.
2. 로그인 쿠키와 세션 식별값: 기기 저장소에 저장하지 않고, 앱이 실행되는 동안 메모리에서 사용합니다.
3. 조회한 학사 정보: 빠른 조회를 위해 일부를 기기에 저장하며, 로그아웃할 때 삭제합니다.
4. 저장한 시간표, 알림 설정, 공지 읽음 기록, 최근 찾은 장소, 메뉴를 연 횟수: 기기에 저장하며, 로그아웃할 때 삭제합니다. 예약된 알림도 함께 취소합니다.
5. 캘린더 일정: 같은 이용자가 다시 로그인했을 때 사용할 수 있도록 로그아웃해도 기기에 학번별로 남습니다.
6. 약관 동의·첫 안내 완료 기록(학번 포함)과 앱 설치 확인 기록: 로그아웃해도 기기에 남습니다.
7. 학번 찾기 입력값: 학교 시스템 조회에 사용하며, 앱의 저장소에 저장하지 않습니다.
8. 상담 신청 입력값: 전화번호와 이메일은 상담 신청에 사용하며, 앱의 저장소에 저장하지 않습니다. 상담 현황과 상세 화면에서 조회한 상담 내용·답변은 빠른 조회를 위해 기기에 저장하며, 로그아웃할 때 삭제합니다.
9. 현재 위치: 앱의 저장소에 저장하지 않습니다. 지도 화면으로 전달되는 정보는 제4조에서 안내합니다.
앱을 삭제하면 앱 저장 공간의 정보가 삭제됩니다. 다만 iOS에서는 로그아웃하지 않고 앱을 삭제하면 학번·비밀번호가 키체인에 남을 수 있으며, 앱을 다시 설치해 처음 실행할 때 삭제합니다. 바로 삭제하려면 앱을 지우기 전에 로그아웃해 주세요. 기기 백업에 포함된 정보는 백업을 관리하는 서비스의 설정에 따라 남을 수 있습니다.
Firebase Analytics 정보의 보유기간은 Google의 정책과 운영자가 설정한 보관 기간에 따릅니다.

제4조 (외부 서비스로의 정보 전송)
본 앱은 기능 제공을 위해 이용자의 기기에서 다음 서비스와 직접 통신합니다. 이 과정에서 IP 주소 등 통신에 필요한 정보가 각 서비스에 전달될 수 있습니다.
1. 대진대학교 시스템: 로그인 정보, 학번 찾기 입력값, 조회에 필요한 정보를 전송합니다. 상담을 신청하면 전화번호, 이메일, 상담 내용 등 제2조의 상담 신청 정보를 전송하며, 이 정보는 신청한 교수에게 전달됩니다. 새 공지 알림을 켜면 앱을 사용하지 않을 때도 공지를 확인하기 위해 접속할 수 있습니다.
2. Kakao 지도: 지도를 불러올 때 기기·브라우저 정보와 표시하려는 지도 영역이 전달될 수 있습니다. 위치 권한을 허용하면 현재 위치가 Kakao 지도 화면에 전달되고, 그 주변 지도를 불러오는 과정에서 위치를 알 수 있는 정보가 Kakao에 전달될 수 있습니다.
3. Open-Meteo: 학교의 고정된 좌표로 날씨와 대기질을 조회합니다. 이용자의 현재 위치는 보내지 않습니다.
4. Google Firebase Analytics: 제2조제5호의 정보를 전송합니다. 개발용 빌드에서는 통계 수집을 끕니다.
각 서비스가 받은 정보는 해당 서비스의 정책에 따라 처리됩니다.

제5조 (개인정보 처리업무의 위탁 및 국외 이전)
앱 사용 통계를 분석하기 위해 다음 서비스를 이용하며, 이 과정에서 정보가 국외로 이전될 수 있습니다.
  • 이전받는 자: Google LLC(Google Firebase Analytics)
  • 문의처: https://support.google.com/policies/troubleshooter/7575787
  • 이전 국가: 미국 등 Google 또는 Google의 수탁자가 시설을 운영하는 국가
  • 이전 일시 및 방법: 앱을 이용할 때 네트워크를 통해 자동 전송
  • 이전 항목: 제2조제5호의 정보
  • 이용 목적: 앱 사용 통계 분석
  • 보유·이용 기간: Google의 정책과 운영자가 설정한 보관 기간에 따름
  • Google 개인정보처리방침: https://policies.google.com/privacy
현재 앱에는 사용 통계 전송만 따로 끄는 기능이 없습니다. 전송을 원하지 않으면 앱 사용을 중단하고 앱을 삭제할 수 있습니다. 앱을 삭제해도 이미 전송된 정보가 바로 삭제되는 것은 아닙니다.

제6조 (이용자의 권리와 행사 방법)
1. 앱에서 조회되는 정보를 확인할 수 있으며, 로그아웃하거나 앱을 삭제하여 제3조에 따라 기기에 저장된 정보를 삭제할 수 있습니다.
2. 캘린더 일정은 앱에서 직접 삭제할 수 있습니다.
3. 대진대학교 시스템에 있는 정보의 열람·정정·삭제는 대진대학교의 담당 부서에 요청해야 합니다.
4. 그 밖의 열람, 정정, 삭제, 처리정지 요청은 제9조의 연락처로 할 수 있습니다.

제7조 (개인정보의 안전성 확보 조치)
1. 자동 로그인을 위한 학번·비밀번호는 iOS 키체인 또는 안드로이드 키스토어를 이용하는 보안 저장소에 보관합니다.
2. 대진대학교 시스템, Open-Meteo와의 통신에는 HTTPS를 사용합니다.
3. 그 밖의 정보는 운영체제가 앱별로 분리하는 저장 공간에 보관합니다.

제8조 (앱 접근권한)
  • 위치(선택): 캠퍼스 지도에 현재 위치를 표시하고 길을 안내하기 위해 사용합니다. 허용하지 않아도 지도의 다른 기능을 사용할 수 있습니다.
  • 알림(선택): 일정, 강의, 새 공지를 알려 주기 위해 사용합니다.
권한은 기기 설정에서 언제든지 변경할 수 있습니다. 안드로이드 앱은 인터넷 연결, 재부팅 후 알림 복원 등 앱 작동에 필요한 권한도 사용합니다. 광고 식별자 권한은 사용하지 않습니다.

제9조 (개인정보 보호책임자)
  • 이메일: woojinsday.official@gmail.com
개인정보 관련 문의, 불만처리, 피해구제는 위 이메일로 요청할 수 있습니다.

제10조 (14세 미만 아동의 개인정보)
본 앱은 14세 미만 아동을 대상으로 하지 않습니다.

제11조 (처리방침의 공개 및 변경)
본 처리방침은 약관 동의 화면, 앱의 MY → 이용약관 → 개인정보 처리방침 보기와 앱 마켓에 등록된 개인정보 처리방침 페이지에서 확인할 수 있습니다. 내용이 변경되면 시행일과 변경 내용을 공개하며, 중요한 변경은 이용자가 쉽게 확인할 수 있도록 별도로 안내합니다.

부칙
  • 최종 개정일자: 2026.12.27
  • 시행일자: 본 개정 내용이 포함된 앱의 배포일
''';

  /// 약관 본문 글자색(v7 디자인 03 값).
  static const _bodyColor = Color(0xFF3F444B);

  @override
  Widget build(BuildContext context) {
    // 흰 바탕이라 상태 표시줄 글자(시계·배터리)를 어둡게 그린다.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 14),
                child: Row(
                  children: [
                    Pressable.icon(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.fill,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 15,
                          color: AppColors.textStrong,
                          semanticLabel: '뒤로',
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 17,
                          height: 1.4,
                          letterSpacing: -0.34,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        26,
                        12,
                        26,
                        32 + MediaQuery.paddingOf(context).bottom,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (showPrivacyLink) ...[
                            const _PrivacyPolicyLink(),
                            const SizedBox(height: 20),
                          ],
                          if (agreedAt != null) ...[
                            Text(
                              '동의 일시: $agreedAt',
                              style: const TextStyle(
                                color: AppColors.textSub,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          ..._buildBodyWidgets(body),
                        ],
                      ),
                    ),
                    // 화면 아래쪽 글자가 흰색으로 흐려지며 끝나는 효과(디자인 03).
                    const Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 90,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x00FFFFFF), Colors.white],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "제N조 (...)" 줄을 소제목으로 보고 굵고 크게, 그 아래 줄들은 본문으로
  /// 렌더링한다. 조항 안에 빈 줄이 있어도 다음 "제N조"가 나오기 전까지는
  /// 같은 조항의 본문으로 묶는다. 첫 "제N조" 앞의 글(머리말)은 소제목 없이
  /// 본문으로만 보여준다.
  List<Widget> _buildBodyWidgets(String body) {
    final headingPattern = RegExp(r'^제\d+조');
    final sections = <(String?, List<String>)>[];
    for (final line in body.trim().split('\n')) {
      if (headingPattern.hasMatch(line)) {
        sections.add((line, <String>[]));
      } else {
        if (sections.isEmpty) sections.add((null, <String>[]));
        sections.last.$2.add(line);
      }
    }

    final widgets = <Widget>[];
    for (var i = 0; i < sections.length; i++) {
      final (heading, lines) = sections[i];
      final rest = lines.join('\n').trim();
      if (heading != null) {
        widgets.add(
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 22, bottom: 8),
            child: Text(
              heading,
              style: const TextStyle(
                color: AppColors.textStrong,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                height: 1.4,
              ),
            ),
          ),
        );
      }
      if (rest.isNotEmpty) {
        widgets.add(
          Text(
            rest,
            style: const TextStyle(
              color: _bodyColor,
              fontSize: 12.5,
              height: 1.4,
              letterSpacing: -0.125,
              fontWeight: FontWeight.w400,
            ),
          ),
        );
      }
    }
    return widgets;
  }
}

/// 이용약관 글 위쪽의 "개인정보 처리방침 보기" 줄. 누르면 처리방침 전문을 연다.
class _PrivacyPolicyLink extends StatelessWidget {
  const _PrivacyPolicyLink();

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: ScreenNames.terms),
          builder: (_) => const TermsDetailScreen(
            title: '개인정보 처리방침',
            body: TermsDetailScreen.privacyPolicyBody,
          ),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.fill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            Expanded(
              child: Text(
                '개인정보 처리방침 보기',
                style: TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 14,
                  height: 1.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
