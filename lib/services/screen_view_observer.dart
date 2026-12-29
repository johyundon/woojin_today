import 'dart:async';

import 'package:flutter/material.dart';

/// 사용 통계에 보내는 화면 이름. 학번·이름·성적, 검색어, 공지 제목처럼 사용자나
/// 내용을 알 수 있는 말은 넣지 않고, 여기에 정해 둔 이름만 쓴다.
abstract final class ScreenNames {
  static const onboarding = '첫 안내';
  static const login = '로그인';
  static const loginComplete = '로그인 완료';
  static const studentIdFind = '학번 찾기';
  static const studentIdResult = '학번 찾기 결과';
  static const termsAgreement = '약관 동의';
  static const terms = '약관 보기';
  static const home = '홈';
  static const timetable = '시간표';
  static const savedTimetables = '저장한 시간표';
  static const syllabus = '강의계획서';
  static const autoTimetable = '자동 시간표';
  static const autoTimetableResult = '자동 시간표 결과';
  static const collection = '모아보기';
  static const search = '검색';
  static const comingSoon = '준비 중';
  static const calendar = '캘린더';
  static const eventEdit = '일정 쓰기';
  static const cafeteria = '학식';
  static const notice = '공지사항';
  static const noticeDetail = '공지 상세';
  static const campusMap = '캠퍼스 지도';
  static const campusMapSearch = '지도 검색';
  static const departmentRank = '학과 등수';
  static const departmentPicker = '학과 고르기';
  static const graduation = '졸업학점';
  static const mileage = '마일리지';
  static const mileageTargets = '장학 대상자 확인';
  static const weather = '날씨';
  static const fileShare = '파일공유';
  static const advisor = '지도교수 상담';
}

/// 보고 있는 화면이 바뀌면 그 이름을 [onScreen]으로 알려 준다. 이름은 화면을 열 때
/// `RouteSettings(name: ScreenNames.…)`로 붙인다. 팝업은 화면으로 세지 않는다.
class ScreenViewObserver extends NavigatorObserver {
  ScreenViewObserver(this.onScreen);

  final void Function(String name) onScreen;

  Route<dynamic>? _current;
  Route<dynamic>? _reported;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _moveTo(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _moveTo(newRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) _moveTo(previousRoute);
  }

  /// 여러 화면을 한꺼번에 닫을 때 스쳐 간 화면은 빼고, 마지막에 남은 화면만 알린다.
  void _moveTo(Route<dynamic>? route) {
    if (route is! PageRoute) return;
    _current = route;
    scheduleMicrotask(() {
      final current = _current;
      if (current == null || current == _reported) return;
      _reported = current;
      final name = current.settings.name;
      // '/'는 앱을 켤 때 잠깐 나오는 첫 화면이다.
      if (name != null && name != Navigator.defaultRouteName) onScreen(name);
    });
  }
}
