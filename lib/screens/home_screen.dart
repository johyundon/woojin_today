import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/academic_schedule_service.dart';
import '../services/cafeteria_menu_service.dart';
import '../services/class_schedule_parser.dart';
import '../services/course_catalog_service.dart';
import '../services/logout_cleaner.dart';
import '../services/my_timetable_service.dart';
import '../services/notice_service.dart';
import '../services/notice_watcher.dart';
import '../services/notification_service.dart';
import '../services/screen_view_observer.dart';
import '../services/service_factory.dart';
import '../services/session_cache.dart';
import '../services/student_info_service.dart';
import '../services/weather_service.dart';
import '../utils/current_semester.dart';
import '../utils/school_break.dart';
import '../utils/weekday_labels.dart';
import 'cafeteria/cafeteria_screen.dart';
import 'calendar/calendar_screen.dart';
import 'collection_screen.dart';
import 'home/home_colors.dart';
import 'home/home_enums.dart';
import 'home/widgets/class_card.dart';
import 'home/widgets/class_sheet.dart';
import 'home/widgets/home_bottom_nav.dart';
import 'home/widgets/home_card.dart';
import 'home/widgets/home_shortcuts.dart';
import 'home/widgets/upcoming_event_card.dart';
import 'home/widgets/home_top_icon_button.dart';
import 'home/services/home_banner_items.dart';
import 'home/widgets/home_notice_list.dart';
import 'home/widgets/meal_section.dart';
import 'home/widgets/my_info_dialog.dart';
import '../theme/ui_colors.dart';
import '../widgets/mascot_sticker.dart';
import '../widgets/pressable.dart';
import 'campus_map/campus_map_screen.dart';
import 'campus_map/models/route_classes.dart';
import 'campus_map/models/room_building.dart';
import 'login_screen.dart';
import 'notice/models/notice_item.dart';
import 'notice/notice_screen.dart';
import 'notice/services/notice_read_storage.dart';
import 'search/app_features.dart';
import 'search/search_screen.dart';
import 'terms_detail_screen.dart';
import 'timetable/models/planned_course.dart';
import 'timetable/services/class_reminder_planner.dart';
import 'timetable/services/class_reminder_settings.dart';
import 'timetable/syllabus_screen.dart';
import 'timetable/timetable_screen.dart';
import 'timetable/widgets/course_remove_dialog.dart';
import 'weather/weather_page.dart';
import 'weather/weather_screen.dart';

/// "우진이의 하루" 홈 화면.
///
/// 맨 위 카드에서 다음 수업과 다가오는 일정을 옆으로 넘겨 보고, 그 아래에 자주 쓰는
/// 기능의 그림 단추, 오늘 학식, 학교 공지를 둔다.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.jsessionId,
    this.wmonid,
    this.userId2,
    this.myTimetableService,
    this.studentInfoService,
    this.cafeteriaMenuService,
    this.now,
    this.noticeWatcher,
    this.noticeService,
    this.scheduleService,
    this.notificationService,
    this.weatherService,
  });

  /// 포털 로그인으로 얻은 세션 쿠키 값. 로그인 화면/스플래시 화면에서 로그인
  /// 완료 화면을 거쳐 그대로 전달된다. 셋 중 하나라도 null이면(세션 없음)
  /// 시간표 조회 자체를 하지 않는다 — 에러가 아니라 정상 상태로 취급한다.
  final String? jsessionId;
  final String? wmonid;
  final String? userId2;

  /// 테스트에서 [MyTimetableService]를 mock으로 주입하기 위한 옵션.
  /// `null`이면 실제 서비스를 만든다.
  final MyTimetableServiceBase? myTimetableService;

  /// 테스트에서 [StudentInfoService]를 mock으로 주입하기 위한 옵션.
  /// `null`이면 실제 서비스를 만든다.
  final StudentInfoServiceBase? studentInfoService;

  /// 테스트에서 학식 서비스를 mock으로 주입하기 위한 옵션. `null`이면 실제
  /// 서비스를 만든다.
  final CafeteriaMenuServiceBase? cafeteriaMenuService;

  /// 테스트에서 "지금 시각"을 고정하기 위한 옵션. 기본값은 `null`이며, 이
  /// 경우 실제 [DateTime.now]를 쓴다. "지금이 수업 시간인지" 판단은 실제
  /// 시계에 좌우되므로, 이 시드 없이는 특정 시각에 의존하는 테스트를 안정적으로
  /// 쓸 수 없다.
  final DateTime Function()? now;

  /// 테스트용. 새 공지 확인([NoticeWatcher])을 가짜로 바꾼다.
  final NoticeWatcher? noticeWatcher;

  /// 테스트용. "학교 공지"가 읽는 공지 서비스를 가짜로 바꾼다.
  final NoticeServiceBase? noticeService;

  /// 테스트용. 방학·계절학기 기간을 읽는 학사일정과 강의시간 알림을 가짜로 바꾼다.
  final AcademicScheduleServiceBase? scheduleService;
  final NotificationService? notificationService;

  /// 테스트용. 날짜 옆 기온을 읽는 날씨 서비스를 가짜로 바꾼다.
  final WeatherService? weatherService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final NoticeWatcher _noticeWatcher;

  /// 공지사항 화면에서 아직 보지 않은 새 공지가 있으면 종 아이콘에 점을 띄운다.
  bool _hasNewNotice = false;

  /// 앱을 열 때의 새 공지 확인. 공지 목록은 이게 끝난 뒤 공지를 읽어, 같은 목록을
  /// 학교에 두 번 묻지 않고 방금 저장된 것을 쓴다.
  Future<void>? _firstNoticeCheck;

  late final MyTimetableServiceBase _myTimetableService;
  late final DateTime Function() _now;
  List<TodayClass> _todayClasses = const [];
  List<CourseCatalogItem> _enrolledCourses = const [];
  bool _timetableLoaded = false;

  /// 내 시간표를 실제로 받아 왔는지. 세션이 없거나 실패하면 false라,
  /// 오늘 수업이 비어 있어도 "공강" 인사말 대신 기본 인사말을 쓴다.
  bool _todayClassesKnown = false;

  late final AcademicScheduleServiceBase _scheduleService =
      widget.scheduleService ?? ServiceFactory.academicSchedule();

  /// 이번 달 학사일정(방학·계절학기 기간 확인용). 못 받았으면 비어 있다.
  List<AcademicScheduleItem> _schedule = const [];

  /// 지금이 방학·계절학기 기간이면 그 기간, 학기 중이거나 모르면 null.
  SchoolBreak? _break;

  late final StudentInfoServiceBase _studentInfoService;
  StudentInfoResponse? _studentInfoData;

  /// 나 화면의 내 정보 줄이 보는 값. 화면을 연 뒤에 늦게 받아 와도
  /// 바로 나온다.
  final _student = ValueNotifier<StudentInfoResponse?>(null);
  bool _studentInfoLoading = true;
  StudentInfoErrorKind? _studentInfoError;

  /// "내 정보" 다이얼로그가 열려 있는 동안 [_loadStudentInfo]가 상태를 바꾸면
  /// 이 콜백으로 다이얼로그도 함께 새로고침한다. `showDialog`로 띄운
  /// 다이얼로그는 메인 화면 트리 밖의 별도 route라, 이 화면의
  /// `setState`만으로는 다시 그려지지 않기 때문이다. 다이얼로그가 닫히면
  /// null로 되돌려 닫힌 다이얼로그에 setState를 호출하지 않게 한다.
  void Function(void Function())? _myInfoDialogRefresh;

  @override
  void initState() {
    super.initState();
    _myTimetableService =
        widget.myTimetableService ?? ServiceFactory.myTimetable();
    _studentInfoService =
        widget.studentInfoService ?? ServiceFactory.studentInfo();
    _now = widget.now ?? DateTime.now;
    _noticeWatcher = widget.noticeWatcher ?? NoticeWatcher();
    WidgetsBinding.instance.addObserver(this);
    _firstNoticeCheck = _checkNotices();
    _loadBanner();
    _loadTodayClasses();
    _loadStudentInfo();
    _loadWeather();
    _scheduleClockTick();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _student.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 앱으로 다시 돌아올 때마다 새 공지를 확인하고, 남은 시간도 바로 다시
  /// 계산한다(앱이 뒤에 있는 동안은 타이머가 멈춰 있기 때문).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkNotices();
      _onClockTick();
      final at = _weatherAt;
      if (at != null && _now().difference(at) >= WeatherPage.refreshAfter) {
        _loadWeather();
      }
    }
  }

  /// 날짜 옆에 적는 지금 기온. 못 받으면 날씨 아이콘만 보인다.
  WeatherResponse? _weather;
  DateTime? _weatherAt;

  Future<void> _loadWeather() async {
    _weatherAt = _now();
    try {
      final weather = await (widget.weatherService ?? WeatherService())
          .fetchWeather();
      if (mounted) setState(() => _weather = weather);
    } catch (e) {
      debugPrint('[Home] 날씨 조회 실패: $e');
    }
  }

  /// "다음 수업까지 N분"과 지금 수업을 시간이 흐르는 대로 갱신하는 타이머.
  /// 화면은 그릴 때 시각을 한 번만 계산하므로, 매 분 0초에 다시 그려 준다
  /// (학교 서버에는 요청하지 않는다).
  Timer? _clockTimer;

  /// 오늘 수업 목록을 만든 날짜. 자정이 지나면 새 날짜로 다시 만든다.
  DateTime? _todayDate;

  void _scheduleClockTick() {
    _clockTimer?.cancel();
    final now = DateTime.now();
    final nextMinute = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute + 1,
    );
    _clockTimer = Timer(nextMinute.difference(now), () {
      _onClockTick();
      _scheduleClockTick();
    });
  }

  void _onClockTick() {
    if (!mounted) return;
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    // 켜 둔 채 날짜가 바뀌면 끝난 일정이 남지 않게 다시 불러온다.
    if (!DateUtils.isSameDay(_bannerDate, now)) _loadBanner();
    setState(() {
      // 시간표를 받은 뒤 날짜가 바뀌었으면(자정을 넘김) 오늘 수업을 새로 만든다.
      if (_todayDate != null && _todayDate != today) {
        _todayClasses = todayClasses(courses: _enrolledCourses, now: now);
        _todayDate = today;
        // 오늘부터 방학이거나 개강했을 수 있어 과목도 다시 정한다.
        _loadTodayClasses();
      }
    });
  }

  /// 새 공지가 올라왔는지 확인하고(알림이 켜져 있으면 알림도 띄움) 종 아이콘의
  /// 점을 갱신한다. 실패해도 조용히 넘어간다([NoticeWatcher.check]).
  Future<void> _checkNotices() async {
    await _noticeWatcher.check();
    await _refreshNoticeDot();
  }

  /// 종 아이콘의 점: 마지막으로 공지사항 화면을 연 뒤 새로 들어온 공지가 있거나,
  /// 게시판에 새 글 표시가 붙은 공지 중 아직 열어 보지 않은 것이 있으면 켠다
  /// (공지사항 화면의 "새 글 N개"와 같은 기준).
  Future<void> _refreshNoticeDot() async {
    final show =
        await _noticeWatcher.hasPending() || await _noticeWatcher.hasUnread();
    if (mounted && show != _hasNewNotice) {
      setState(() => _hasNewNotice = show);
    }
  }

  /// "내 정보" 다이얼로그에 쓸 학생 정보를 홈 화면 진입 시 한 번만 불러와
  /// 캐싱한다(날씨 조회와 동일한 패턴). 다이얼로그를 열 때마다 다시
  /// 불러오지 않는 이유는, 이 정보가 세션 동안 바뀌지 않는 정적인 값이고
  /// (날씨처럼 "계속 바뀌는" 데이터가 아니다), 아바타 메뉴를 여러 번 열어도
  /// 매번 네트워크 호출을 하는 건 불필요하기 때문이다.
  ///
  /// userId2가 없으면(세션 정보 없음) 네트워크 호출 자체를 하지 않고 바로
  /// "세션 만료" 에러로 처리한다. 호출 중 발생하는 예외는 원인별로 구분해
  /// 저장한다 — 네트워크/서버/파싱 실패는 서로 다른 사용자 안내가 필요하다.
  Future<void> _loadStudentInfo({bool forceRefresh = false}) async {
    final userId2 = widget.userId2;
    if (userId2 == null) {
      _updateStudentInfoState(() {
        _studentInfoLoading = false;
        _studentInfoData = null;
        _studentInfoError = StudentInfoErrorKind.sessionExpired;
      });
      return;
    }

    _updateStudentInfoState(() {
      _studentInfoLoading = true;
      _studentInfoError = null;
    });

    try {
      final info = await SessionCache.getStudentInfo(
        _studentInfoService,
        userId2: userId2,
        forceRefresh: forceRefresh,
      );
      _updateStudentInfoState(() {
        _studentInfoData = info;
        _studentInfoLoading = false;
        _studentInfoError = null;
      });
    } on StudentInfoNetworkException catch (e) {
      debugPrint('[Home] 내 정보 조회 실패(네트워크): $e');
      _updateStudentInfoState(() {
        _studentInfoLoading = false;
        _studentInfoError = StudentInfoErrorKind.network;
      });
    } on StudentInfoServerException catch (e) {
      debugPrint('[Home] 내 정보 조회 실패(서버): $e');
      _updateStudentInfoState(() {
        _studentInfoLoading = false;
        _studentInfoError = StudentInfoErrorKind.server;
      });
    } on StudentInfoParseException catch (e) {
      debugPrint('[Home] 내 정보 조회 실패(파싱): $e');
      _updateStudentInfoState(() {
        _studentInfoLoading = false;
        _studentInfoError = StudentInfoErrorKind.parse;
      });
    } catch (e) {
      debugPrint('[Home] 내 정보 조회 실패(알 수 없음): $e');
      _updateStudentInfoState(() {
        _studentInfoLoading = false;
        _studentInfoError = StudentInfoErrorKind.parse;
      });
    }
  }

  /// [_studentInfoLoading]/[_studentInfoData]/[_studentInfoError] 중 하나를
  /// 바꾸는 공통 경로. 이 화면의 `setState` 외에, 지금 "내 정보" 다이얼로그가
  /// 열려 있다면([_myInfoDialogRefresh]가 non-null) 그 다이얼로그도 같이
  /// 새로고침한다.
  void _updateStudentInfoState(void Function() updates) {
    if (!mounted) return;
    setState(updates);
    _student.value = _studentInfoData;
    _myInfoDialogRefresh?.call(() {});
  }

  /// 세션이 있으면(jsessionId/wmonid/userId2 전부 non-null) 내 시간표에서
  /// 오늘 수업 목록을 만들어 "다음 수업" 카드에 쓴다. 세션이 없거나 네트워크/서버/파싱 등 어떤 예외가 나도 조용히
  /// 빈 목록으로 남긴다 — 스낵바/다이얼로그 등 방해 UI는 쓰지 않는다(날씨
  /// 에러 처리와 동일한 원칙).
  Future<void> _loadTodayClasses() async {
    final jsessionId = widget.jsessionId;
    final wmonid = widget.wmonid;
    final userId2 = widget.userId2;
    if (jsessionId == null || wmonid == null || userId2 == null) {
      setState(() => _timetableLoaded = true);
      return;
    }

    _schedule = await _loadBreakSchedule();
    if (!mounted) return;
    final schoolBreak = schoolBreakOn(_schedule, _now());
    _break = schoolBreak;
    SessionCache.breakCourses = schoolBreak == null ? null : const [];
    if (schoolBreak?.kind == SchoolBreakKind.vacation) {
      _showTodayClasses(const []);
      return;
    }

    try {
      final semester = _semester;
      final myTimetable = await SessionCache.getMyTimetable(
        _myTimetableService,
        year: semester.year,
        semester: semester.semester,
        jsessionId: jsessionId,
        wmonid: wmonid,
        userId2: userId2,
      );
      if (!mounted) return;
      if (schoolBreak == null) {
        SessionCache.lastMyTimetable = myTimetable;
      } else {
        SessionCache.breakCourses = myTimetable.courses;
      }
      _showTodayClasses(myTimetable.courses);
    } catch (e) {
      debugPrint('[Home] 오늘 수업 조회 실패: $e');
      if (!mounted) return;
      setState(() {
        _timetableLoaded = true;
        if (schoolBreak != null) {
          // 켜 둔 채 계절학기로 넘어왔으면 지난 학기 수업을 남기지 않는다.
          _todayClasses = const [];
          _enrolledCourses = const [];
          _todayClassesKnown = false;
        }
      });
    }
  }

  /// 지금 듣는 학기(방학이면 계절학기).
  ({int year, int semester}) get _semester => switch (_break) {
    null => estimateCurrentSemester(_now()),
    final now => (year: now.year, semester: now.semester),
  };

  void _showTodayClasses(List<CourseCatalogItem> courses) {
    setState(() {
      final now = _now();
      _todayClasses = todayClasses(courses: courses, now: now);
      _todayDate = DateTime(now.year, now.month, now.day);
      _enrolledCourses = courses;
      _timetableLoaded = true;
      _todayClassesKnown = true;
    });
    _syncClassRemindersForBreak(courses);
  }

  /// 방학·계절학기 기간을 알려고 이번 달 학사일정을 읽는다. 기간은 거의 바뀌지
  /// 않으므로 저장된 것이 있으면 오래됐어도 쓰고, 없을 때만 학교에 묻는다. 학교가
  /// 늦으면 기다리지 않고 학기 중으로 본다.
  Future<List<AcademicScheduleItem>> _loadBreakSchedule() async {
    final now = _now();
    try {
      final saved = await AcademicScheduleService.readSaved(
        now.year,
        now.month,
      );
      if (saved != null && saved.isNotEmpty) return saved;
      return await _scheduleService
          .fetchMonth(now.year, now.month)
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('[Home] 방학 기간 확인 실패: $e');
      return const [];
    }
  }

  /// 매주 울리는 강의시간 알림을 방학에는 지우고(계절학기를 들으면 그 과목으로
  /// 바꾸고), 개강하면 학기 과목으로 한 번 다시 예약한다. 꺼 두었으면 건드리지
  /// 않는다.
  Future<void> _syncClassRemindersForBreak(
    List<CourseCatalogItem> courses,
  ) async {
    final onBreak = _break != null;
    final settings = ClassReminderSettings();
    if (!await settings.isEnabled()) return;
    if (!onBreak && (courses.isEmpty || !await settings.isPaused())) return;
    try {
      await rescheduleClassReminders(
        widget.notificationService ?? NotificationService.instance,
        courses.map(PlannedCourse.fromCatalogItem).toList(),
        _now(),
      );
      await settings.setPaused(onBreak);
    } catch (e) {
      debugPrint('[Home] 강의시간 알림 바꾸기 실패: $e');
    }
  }

  // 탭 화면(시간표/학식/챙길 것/나)으로 가는 경로. 하단 탭 바에서 서로 오갈 때도
  // 같은 경로를 쓰려고 따로 만들어 둔다.
  Route<void> _timetableRoute() => MaterialPageRoute(
    settings: const RouteSettings(name: ScreenNames.timetable),
    builder: (_) => TimetableScreen(
      jsessionId: widget.jsessionId,
      wmonid: widget.wmonid,
      userId2: widget.userId2,
      onTabTap: _goToTab,
    ),
  );

  Route<void> _collectionRoute() => MaterialPageRoute(
    settings: const RouteSettings(name: ScreenNames.collection),
    builder: (_) => CollectionScreen(
      userId2: widget.userId2,
      onTabTap: _goToTab,
      student: _student,
      onMyInfo: _showMyInfoDialog,
      onTerms: _openTerms,
      onLogout: _confirmLogout,
      onSearch: _openSearch,
    ),
  );

  Route<void> _calendarRoute() => _refreshEventCardAfter(
    MaterialPageRoute(
      settings: const RouteSettings(name: ScreenNames.calendar),
      builder: (_) => CalendarScreen(onTabTap: _goToTab),
    ),
  );

  Route<void> _cafeteriaRoute([DateTime? date]) => MaterialPageRoute(
    settings: const RouteSettings(name: ScreenNames.cafeteria),
    builder: (_) => CafeteriaScreen(
      initialDate: date,
      service: widget.cafeteriaMenuService,
      onTabTap: _goToTab,
    ),
  );

  void _openCafeteria([DateTime? date]) {
    Navigator.of(context).push(_cafeteriaRoute(date));
  }

  void _openWeather() {
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.weather),
        builder: (_) => const WeatherPage(),
      ),
    );
  }

  void _openTimetable() {
    Navigator.of(context).push(_timetableRoute());
  }

  void _openSearch() {
    Navigator.of(context).push(
      // 검색에서도 캘린더로 갈 수 있다.
      _refreshEventCardAfter(
        MaterialPageRoute(
          settings: const RouteSettings(name: ScreenNames.search),
          builder: (_) => SearchScreen(
            links: FeatureLinks(userId2: widget.userId2, onTabTap: _goToTab),
          ),
        ),
      ),
    );
  }

  void _openCollection() {
    Navigator.of(context).push(_collectionRoute());
  }

  /// 공지사항 화면이 열리면서 새 공지 표시를 지우므로 점도 바로 끄고, 돌아오면
  /// 안 읽은 새 글이 남았는지 다시 본다.
  Future<void> _openNotice() async {
    setState(() => _hasNewNotice = false);
    await Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.notice),
        builder: (_) => NoticeScreen(watcher: _noticeWatcher),
      ),
    );
    final read = await _readStorage.load();
    if (mounted) setState(() => _readNotices = read);
    // 공지사항 화면에서 다 읽지 않았으면 점을 다시 켠다.
    await _refreshNoticeDot();
  }

  /// 길찾기: 앞 수업 건물(있으면)에서 다음 수업 건물까지 채운 채 지도를 연다.
  void _openCampusMap({
    String? origin,
    String? destination,
    RouteClasses? classes,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.campusMap),
        builder: (_) => CampusMapScreen(
          initialOriginBuilding: origin,
          initialDestinationBuilding: destination,
          initialRouteClasses: classes,
        ),
      ),
    );
  }

  /// 일정 카드를 다시 읽게 할 때 올린다(그 카드의 key로 쓴다).
  int _eventRowVersion = 0;

  /// [route]가 닫히면 캘린더에서 추가·수정한 일정이 보이게 다시 읽는다.
  /// 탭 바로 다른 탭에 가면서 걷어낸 경우도 닫힌 것으로 친다.
  Route<void> _refreshEventCardAfter(Route<void> route) {
    route.popped.then((_) {
      if (mounted) setState(() => _eventRowVersion++);
    });
    return route;
  }

  void _openCalendar() {
    Navigator.of(context).push(_calendarRoute());
  }

  /// 일정 카드의 학사일정과 "학교 공지". 못 받았으면 비어 있다.
  List<HomeBannerItem> _banner = const [];
  bool _bannerLoaded = false;

  /// 읽은 공지. 공지사항 화면과 같은 저장소를 쓴다.
  late final _readStorage = NoticeReadStorage();
  Set<String> _readNotices = const {};

  /// [_banner]를 불러온 날.
  late DateTime _bannerDate;

  /// 새 공지 확인이 끝난 뒤 저장된 공지를 쓴다.
  Future<void> _loadBanner() async {
    _bannerDate = _now();
    try {
      await _firstNoticeCheck;
      final items = await loadHomeBannerItems(
        notices: widget.noticeService ?? ServiceFactory.notice(),
        schedule: _scheduleService,
        now: _now(),
      );
      final read = await _readStorage.load();
      if (!mounted) return;
      setState(() {
        _readNotices = read;
        _banner = items;
        _bannerLoaded = true;
      });
    } catch (e) {
      debugPrint('[Home] 공지·학사일정 불러오기 실패: $e');
    }
  }

  Future<void> _markNoticeRead(NoticeItem notice) async {
    final read = {...await _readStorage.load(), notice.key};
    if (mounted) setState(() => _readNotices = read);
    await _readStorage.save(read);
    await _refreshNoticeDot();
  }

  void _openTerms() {
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.terms),
        builder: (_) => const TermsDetailScreen(
          title: '이용약관',
          body: TermsDetailScreen.termsOfServiceBody,
          showPrivacyLink: true,
        ),
      ),
    );
  }

  /// 로그아웃은 이 기기에 저장한 시간표·일정까지 지우므로 한 번 더 묻는다.
  Future<void> _confirmLogout() async {
    final ok = await showAppConfirmModal(
      context,
      title: '로그아웃할까요?',
      message: '이 휴대폰에 저장한 시간표와 일정도 지워져요.',
      cancelLabel: '취소',
      confirmLabel: '로그아웃',
    );
    if (ok && mounted) await _logout();
  }

  /// 로그아웃하면 다른 학생이 같은 기기로 재로그인할 수 있으므로, 기기에 남은
  /// 이전 사용자의 데이터(자동 로그인 정보, 캐시, 저장한 시간표·일정, 예약
  /// 알림 등)를 전부 지운 뒤 로그인 화면으로 간다.
  Future<void> _logout() async {
    await clearUserDataOnLogout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.login),
        builder: (_) => const LoginScreen(),
      ),
      (route) => false,
    );
  }

  /// 홈 위에 열린 탭 화면(시간표/학식/챙길 것/나)의 하단 탭 바를 눌렀을 때. 지금
  /// 화면을 닫고 홈으로 돌아가는 게 아니라, 누른 탭의 화면으로 바로 바꿔 준다 —
  /// 홈 위의 화면들을 걷어내고 그 탭 화면 하나만 올리므로 뒤로가기는 홈으로 간다.
  /// 홈 탭은 홈으로 돌아간다.
  void _goToTab(int index) {
    switch (index) {
      case HomeTab.timetable:
        Navigator.of(context)
            .pushAndRemoveUntil(_timetableRoute(), (route) => route.isFirst);
      case HomeTab.me:
        Navigator.of(context)
            .pushAndRemoveUntil(_collectionRoute(), (route) => route.isFirst);
      case HomeTab.today:
        Navigator.of(context).popUntil((route) => route.isFirst);
      case HomeTab.todo:
        Navigator.of(context)
            .pushAndRemoveUntil(_calendarRoute(), (route) => route.isFirst);
      case HomeTab.cafeteria:
        Navigator.of(context)
            .pushAndRemoveUntil(_cafeteriaRoute(), (route) => route.isFirst);
    }
  }

  /// 하단 탭 바의 탭을 눌렀을 때. 오늘 탭은 이미 이 화면이라 아무것도 하지 않는다.
  void _onTabTap(int index) {
    switch (index) {
      case HomeTab.timetable:
        _openTimetable();
      case HomeTab.me:
        _openCollection();
      case HomeTab.todo:
        _openCalendar();
      case HomeTab.cafeteria:
        _openCafeteria();
    }
  }

  /// "내 정보" 모달 (Figma node 6:17). 홈 화면 진입 시 미리 불러온(또는
  /// 로딩/에러 중인) [_studentInfoData]/[_studentInfoLoading]/
  /// [_studentInfoError]를 그대로 보여준다. [StatefulBuilder]의 로컬
  /// setState를 [_myInfoDialogRefresh]에 등록해두면, 다이얼로그가 열려 있는
  /// 동안 [_loadStudentInfo]가 끝나도(최초 로딩이 늦게 끝나는 경우나
  /// "다시 시도" 모두) 다이얼로그 내용이 함께 갱신된다. 다이얼로그가 닫히면
  /// 콜백을 반드시 해제한다 — 그러지 않으면 닫힌 다이얼로그의 setState를
  /// 호출하려다 에러가 난다.
  Future<void> _showMyInfoDialog() async {
    final colors = HomeColors(false);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          _myInfoDialogRefresh = setDialogState;
          return MyInfoDialog(
            colors: colors,
            loading: _studentInfoLoading,
            data: _studentInfoData,
            error: _studentInfoError,
            onRetry: () => _loadStudentInfo(forceRefresh: true),
            onGoToLogin: () => Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(
                settings: const RouteSettings(name: ScreenNames.login),
                builder: (_) => const LoginScreen(),
              ),
              (route) => false,
            ),
          );
        },
      ),
    );
    _myInfoDialogRefresh = null;
  }

  /// 위쪽 카드들: 오늘 남은 수업(없으면 우진이 카드), 그 뒤에 다가오는 일정.
  List<Widget> _cards(DateTime now) {
    final nowMinutes = now.hour * 60 + now.minute;
    final left = [
      for (final (i, item) in _todayClasses.indexed)
        if (item.slot.endMinutes > nowMinutes) i,
    ];
    return [
      if (left.isEmpty) _dayCard(now),
      for (final i in left) _classCard(i, nowMinutes, main: i == left.first),
      // 챙길 것 화면에서 돌아오면 다시 읽는다.
      UpcomingEventCard(
        key: ValueKey(_eventRowVersion),
        now: now,
        onTap: _openCalendar,
        schedule: _scheduleService,
        onShown: (title) => setState(() => _shownEvent = title),
      ),
      for (final item in _banner)
        if (item.event case final event? when event.title != _shownEvent)
          EventCard(
            title: event.title,
            date: periodText(event.start, event.end, now),
            dday: ddayLabel(event.start, event.end, now),
            due: isDueSoon(event.start, event.end, now),
            onTap: _openCalendar,
          ),
    ];
  }

  Widget _classCard(int index, int nowMinutes, {required bool main}) {
    final item = _todayClasses[index];
    final room = shortRoom(roomForSlot(item));
    final destination = buildingForRoom(room);
    // 걷는 거리: 오늘 바로 앞 수업 강의실 건물 → 이 수업 강의실 건물.
    final before = index > 0 ? _todayClasses[index - 1] : null;
    final origin = before == null ? null : buildingForRoom(roomForSlot(before));
    void directions() => _openCampusMap(
      origin: origin?.name,
      destination: destination?.name,
      classes: origin != null && before != null
          ? RouteClasses(from: before, to: item)
          : null,
    );
    return ClassCard(
      key: ValueKey('${item.course.courseCode}-${item.slot.startMinutes}'),
      item: item,
      room: room,
      nowMinutes: nowMinutes,
      main: main,
      seasonal: _break != null,
      origin: origin,
      destination: destination,
      onDirectionsTap: directions,
      onSyllabusTap: () => _openSyllabus(item.course),
      onTap: () => showClassSheet(
        context,
        item: item,
        room: room,
        nowMinutes: nowMinutes,
        origin: origin,
        destination: destination,
        onDirectionsTap: directions,
        onTimetableTap: _openTimetable,
      ),
    );
  }

  void _openSyllabus(CourseCatalogItem course) {
    final semester = _semester;
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.syllabus),
        builder: (_) => SyllabusScreen(
          course: course,
          year: semester.year,
          semester: semester.semester,
          jsessionId: widget.jsessionId,
          wmonid: widget.wmonid,
          userId2: widget.userId2,
        ),
      ),
    );
  }

  Widget _dayCard(DateTime now) {
    var upcoming = nextClassAfterToday(courses: _enrolledCourses, now: now);
    if (upcoming != null) {
      // 종강 직전이면 그 요일은 이미 방학이라 알려 주지 않는다.
      final daysAhead =
          (Weekday.values.indexOf(upcoming.day) + 1 - now.weekday - 1) % 7 + 1;
      final date = DateTime(now.year, now.month, now.day + daysAhead);
      if (schoolBreakOn(_schedule, date)?.kind != _break?.kind) upcoming = null;
    }
    final day = upcoming == null ? -1 : Weekday.values.indexOf(upcoming.day);
    final onVacation =
        _break != null && _todayClassesKnown && _enrolledCourses.isEmpty;
    return DayCard(
      loaded: _timetableLoaded,
      known: _todayClassesKnown,
      hadClassesToday: _todayClasses.isNotEmpty,
      now: now,
      vacation: onVacation ? _break : null,
      vacationDays: vacationOn(_schedule, now),
      upcoming: upcoming,
      upcomingDayLabel: day < 0
          ? ''
          : day == now.weekday % 7
          ? '내일'
          : '${weekdayLabelsMonFirst[day]}요일',
      onTimetableTap: _openTimetable,
      onCalendarTap: _openCalendar,
    );
  }

  /// 맨 위 줄: 우진이, 오늘 날짜, 학교 이름, 날씨, 검색, 알림.
  Widget _header(DateTime now) {
    const color = UiColors.ink;
    final weather = _weather;
    final dateLabel =
        '${now.month}월 ${now.day}일 ${weekdayLabelsMonFirst[now.weekday - 1]}요일';
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 8, 12),
      child: Row(
        children: [
          const MascotFace(size: 40),
          const SizedBox(width: 10),
          Expanded(
            // 좁은 화면에서 글자가 잘리지 않게 줄인다.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dateLabel,
                    style: const TextStyle(
                      color: UiColors.blueText,
                      fontSize: 13,
                      height: 1.3,
                      letterSpacing: -0.3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Text(
                    '대진대학교',
                    style: TextStyle(
                      color: color,
                      fontSize: 19,
                      height: 1.25,
                      letterSpacing: -0.8,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Semantics(
            button: true,
            label: '날씨',
            child: Pressable(
              onTap: _openWeather,
              child: Container(
                height: 44,
                color: Colors.transparent,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      weather == null
                          ? Icons.wb_cloudy_rounded
                          : weatherIconFor(
                              weather.currentWeatherCode,
                              isDay: weather.isDay,
                            ),
                      size: 20,
                      color: weather == null
                          ? UiColors.navOff
                          : weatherColorFor(weather.currentWeatherCode),
                    ),
                    if (weather != null) ...[
                      const SizedBox(width: 5),
                      Text(
                        '${weather.currentTemp.round()}도',
                        style: const TextStyle(
                          color: color,
                          fontSize: 15,
                          letterSpacing: -0.4,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          HomeV7IconButton(
            icon: HomeV7IconButton.searchIcon,
            semanticLabel: '검색',
            color: color,
            onTap: _openSearch,
          ),
          HomeV7IconButton(
            icon: HomeV7IconButton.notificationsIcon,
            semanticLabel: '알림',
            color: color,
            onTap: _openNotice,
            dot: _hasNewNotice,
          ),
        ],
      ),
    );
  }

  /// 첫 일정 카드가 보여 주는 제목. 뒤의 학사일정 카드에서는 뺀다.
  String? _shownEvent;

  @override
  Widget build(BuildContext context) {
    final now = _now();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: UiColors.page,
        bottomNavigationBar: HomeBottomNav(
          selectedIndex: HomeTab.today,
          onTap: _onTabTap,
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.only(
            top: MediaQuery.paddingOf(context).top,
            bottom: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(now),
              HomeCardRow(children: _cards(now)),
              const SizedBox(height: 8),
              HomeShortcuts(
                links: FeatureLinks(userId2: widget.userId2),
                onNotice: _openNotice,
              ),
              const SizedBox(height: 8),
              MealSection(
                now: now,
                onTap: _openCafeteria,
                service: widget.cafeteriaMenuService,
              ),
              HomeNoticeList(
                loaded: _bannerLoaded,
                now: now,
                read: _readNotices,
                onOpened: _markNoticeRead,
                notices: [
                  for (final item in _banner)
                    if (item.notice case final notice?) notice,
                ],
                onMore: _openNotice,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
