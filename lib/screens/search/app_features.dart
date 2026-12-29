import 'package:flutter/material.dart';

import '../../config/advisor_submit_config.dart';
import '../../services/screen_view_observer.dart';
import '../advisor/advisor_consultation_screen.dart';
import '../cafeteria/cafeteria_screen.dart';
import '../calendar/calendar_screen.dart';
import '../campus_map/campus_map_screen.dart';
import '../fileshare/fileshare_screen.dart';
import '../graduation/graduation_credit_screen.dart';
import '../home/rank/department_rank_screen.dart';
import '../mileage/mileage_screen.dart';
import '../notice/notice_screen.dart';
import '../timetable/widgets/timetable_notice_dialog.dart';
import '../weather/weather_page.dart';
import 'feature_usage_store.dart';

/// 기능 화면을 열 때 필요한, 홈에서 받아 온 값.
class FeatureLinks {
  const FeatureLinks({this.userId2, this.onTabTap});

  /// 포털 로그인으로 얻은 본인 SSO uid(학과 등수·졸업학점·파일공유·지도교수 상담).
  final String? userId2;

  /// 홈의 하단 탭 이동([HomeTab] 번호). 시간표는 세션 쿠키가 필요해 이 경로로 연다.
  final ValueChanged<int>? onTabTap;
}

/// 앱 기능 하나. 나 화면과 검색 화면이 같은 목록을 쓴다.
class AppFeature {
  const AppFeature({
    required this.label,
    required this.description,
    required this.icon,
    required this.color,
    required this.open,
    this.keywords = const [],
  });

  final String label;
  final String description;
  final IconData icon;

  /// 검색에서 아이콘에 칠하는 색.
  final Color color;

  /// 이름·설명에 없는 말로도 찾을 수 있게 하는 검색어(예: 학식 → 밥, 점심).
  final List<String> keywords;

  final void Function(BuildContext context, FeatureLinks links) open;

  /// 연 횟수를 기록하고 [open]한다. 나·검색 화면은 이걸로 연다.
  void openAndRecord(BuildContext context, FeatureLinks links) {
    const FeatureUsageStore().record(label);
    open(context, links);
  }

  /// 이름·설명·검색어 중 하나에 [query]가 들어 있는지(띄어쓰기·대소문자 무시).
  bool matches(String query) {
    final q = normalizeSearchText(query);
    if (q.isEmpty) return false;
    return [
      label,
      description,
      ...keywords,
    ].any((t) => normalizeSearchText(t).contains(q));
  }
}

/// 검색 비교용: 띄어쓰기를 빼고 영문은 소문자로.
String normalizeSearchText(String text) =>
    text.replaceAll(RegExp(r'\s+'), '').toLowerCase();

void _push(BuildContext context, String name, Widget screen) {
  Navigator.of(context).push(
    MaterialPageRoute(
      settings: RouteSettings(name: name),
      builder: (_) => screen,
    ),
  );
}

/// 앱 기능 목록.
abstract final class AppFeatures {
  static final timetable = AppFeature(
    label: '시간표',
    description: '다음 수업을 확인해요',
    icon: Icons.calendar_month_rounded,
    color: const Color(0xFF0A78E6),
    keywords: const ['수업', '강의', '과목', '강의실', '수강'],
    open: (context, links) => links.onTabTap?.call(0),
  );

  static final cafeteria = AppFeature(
    label: '학식',
    description: '오늘 메뉴를 봐요',
    icon: Icons.restaurant_rounded,
    color: const Color(0xFFF08C00),
    keywords: const ['식당', '메뉴', '밥', '점심', '저녁', '아침', '학생식당'],
    open: (context, links) => _push(
      context,
      ScreenNames.cafeteria,
      CafeteriaScreen(onTabTap: links.onTabTap),
    ),
  );

  static final calendar = AppFeature(
    label: '챙길 것',
    description: '학사일정을 확인해요',
    icon: Icons.event_rounded,
    color: const Color(0xFF3B5BDB),
    keywords: const ['일정', '캘린더', '달력', '시험', '방학', '개강'],
    open: (context, links) => _push(
      context,
      ScreenNames.calendar,
      CalendarScreen(onTabTap: links.onTabTap),
    ),
  );

  static final notice = AppFeature(
    label: '공지사항',
    description: '학교 소식을 확인해요',
    icon: Icons.campaign_rounded,
    color: const Color(0xFFE03131),
    keywords: const ['공지', '소식', '안내', '게시판'],
    open: (context, links) =>
        _push(context, ScreenNames.notice, const NoticeScreen()),
  );

  static final departmentRank = AppFeature(
    label: '학과 등수',
    description: '내 학과 등수를 봐요',
    icon: Icons.leaderboard_rounded,
    color: const Color(0xFF7048E8),
    keywords: const ['등수', '석차', '순위', '성적', '평점', '학점'],
    open: (context, links) => _push(
      context,
      ScreenNames.departmentRank,
      DepartmentRankScreen(isDark: true, userId2: links.userId2),
    ),
  );

  static final graduationCredit = AppFeature(
    label: '졸업학점',
    description: '남은 학점을 확인해요',
    icon: Icons.school_rounded,
    color: const Color(0xFF3B5BDB),
    keywords: const ['졸업', '학점', '이수'],
    open: (context, links) => _push(
      context,
      ScreenNames.graduation,
      GraduationCreditScreen(userId2: links.userId2),
    ),
  );

  static final mileage = AppFeature(
    label: '마일리지',
    description: '내 마일리지를 확인해요',
    icon: Icons.stars_rounded,
    color: const Color(0xFFE8A500),
    keywords: const ['장학', '장학금', '포인트', '점수'],
    open: (context, links) =>
        _push(context, ScreenNames.mileage, const MileageScreen()),
  );

  /// 캠퍼스 지도와 같은 화면을 열어 메뉴가 중복돼 나·검색 목록에서 뺐다.
  /// 검색어는 [campusMap]으로 옮겼다. 다시 쓸 일이 있을 때를 위해 정의만 남겨 둔다.
  static final consecutiveClasses = AppFeature(
    label: '연강',
    description: '다음 수업까지 길을 봐요',
    icon: Icons.timelapse_rounded,
    color: const Color(0xFF0A78E6),
    keywords: const ['이동', '이동시간', '쉬는시간'],
    open: (context, links) =>
        _push(context, ScreenNames.campusMap, const CampusMapScreen()),
  );

  static final weather = AppFeature(
    label: '날씨',
    description: '오늘 학교 날씨를 봐요',
    icon: Icons.wb_sunny_rounded,
    color: const Color(0xFF1098AD),
    keywords: const ['기온', '비', '미세먼지', '우산'],
    open: (context, links) =>
        _push(context, ScreenNames.weather, const WeatherPage()),
  );

  static final campusMap = AppFeature(
    label: '캠퍼스 지도',
    description: '강의실 위치를 찾아요',
    icon: Icons.map_rounded,
    color: const Color(0xFF0A78E6),
    keywords: const [
      '지도', '길찾기', '건물', '위치',
      // 예전 "연강" 메뉴의 검색어(같은 화면이라 하나로 합침).
      '연강', '이동', '이동시간', '쉬는시간',
    ],
    open: (context, links) =>
        _push(context, ScreenNames.campusMap, const CampusMapScreen()),
  );

  static final fileShare = AppFeature(
    label: '파일공유',
    description: '파일을 주고받아요',
    icon: Icons.folder_shared_rounded,
    color: const Color(0xFF1C7ED6),
    keywords: const ['파일', '공유', '자료'],
    open: (context, links) => fileShareReady
        ? _push(
            context,
            ScreenNames.fileShare,
            FileShareScreen(userId2: links.userId2),
          )
        : showTimetableNoticeDialog(
            context,
            icon: Icons.construction_rounded,
            title: '준비 중인 기능이에요',
            message: '파일공유는 곧 열릴 예정이에요.',
          ),
  );

  /// 파일공유를 보여 줄지. 완성되지 않은 기능이 메뉴에 있으면 앱스토어
  /// 심사(2.1)에서 문제가 될 수 있어 나·검색에서 숨긴다(2026-11-29).
  /// 화면 코드는 지우지 않고 남겨 둔다. 다시 켤 때는 ios/Runner/Info.plist와
  /// AndroidManifest.xml에 주석으로 남겨 둔 권한·공유 설정도 되살려야 한다.
  static const bool fileShareReady = false;

  /// 지도교수 상담을 보여 줄지. 실제 신청이 꺼져 있으면 완성되지 않은 기능이므로
  /// 나·검색에서 숨긴다(2026-11-29). 화면 코드는 남겨 둔다.
  static const bool advisorReady = kAllowRealAdvisorSubmit;

  static final advisor = AppFeature(
    label: '지도교수 상담',
    description: '교수님과 상담해요',
    icon: Icons.forum_rounded,
    color: const Color(0xFFD6336C),
    keywords: const ['상담', '상담 예약', '교수', '면담'],
    open: (context, links) => _push(
      context,
      ScreenNames.advisor,
      AdvisorConsultationScreen(userId2: links.userId2),
    ),
  );

  static final all = [
    timetable,
    cafeteria,
    calendar,
    notice,
    departmentRank,
    graduationCredit,
    mileage,
    weather,
    campusMap,
    if (fileShareReady) fileShare,
    if (advisorReady) advisor,
  ];
}
