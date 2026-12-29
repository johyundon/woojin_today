import 'dart:async';

import 'package:flutter/material.dart';

import '../services/screen_view_observer.dart';
import '../services/session_cache.dart';
import '../services/terms_acceptance_storage.dart';
import 'calendar/services/calendar_reminder_restore.dart';
import 'home_screen.dart';
import 'student_id_login_complete_screen.dart';
import 'terms_agreement_screen.dart';

/// 로그인에 성공한 뒤 보여줄 화면을 고른다. 로그인 화면, 자동 로그인
/// (스플래시), 약관 동의 직후가 모두 이 규칙을 따른다.
///
/// 이 학번이 지금 버전 약관에 동의하지 않았으면 약관 화면, 동의했으면
/// 로그인 완료 화면이다. [autoLogin]이면 직접 로그인한 것이 아니므로 완료
/// 화면(2초) 없이 바로 홈으로 간다. 온보딩은 로그인 전에 스플래시가 보여준다.
Future<Widget> postLoginScreen({
  required String userId,
  String? jsessionId,
  String? wmonid,
  String? userId2,
  TermsAcceptanceStorage? storage,
  bool autoLogin = false,
}) async {
  // 학번별로 저장하는 캘린더 일정이 이 학생의 칸을 읽도록 기억하고, 로그아웃 때
  // 지워졌던 일정 알림을 다시 건다(기다리지 않음).
  SessionCache.userId = userId;
  unawaited(restoreCalendarReminders());
  final s = storage ?? TermsAcceptanceStorage();
  if (!await s.hasAccepted(userId)) {
    return TermsAgreementScreen(
      userId: userId,
      jsessionId: jsessionId,
      wmonid: wmonid,
      userId2: userId2,
    );
  }
  if (autoLogin) {
    return HomeScreen(jsessionId: jsessionId, wmonid: wmonid, userId2: userId2);
  }
  return StudentIdLoginCompleteScreen(
    jsessionId: jsessionId,
    wmonid: wmonid,
    userId2: userId2,
  );
}

/// [postLoginScreen]이 고른 화면으로 가는 길. 사용 통계에 쓸 화면 이름을 붙인다.
Route<void> postLoginRoute(Widget next) => MaterialPageRoute(
  settings: RouteSettings(
    name: switch (next) {
      HomeScreen() => ScreenNames.home,
      TermsAgreementScreen() => ScreenNames.termsAgreement,
      _ => ScreenNames.loginComplete,
    },
  ),
  builder: (_) => next,
);
