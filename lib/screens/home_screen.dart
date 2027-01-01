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
import 'home/services/home_notices.dart';
import 'home/widgets/home_notice_banner.dart';
import 'notice/models/notice_item.dart';
import '../services/notification_service.dart';
import '../services/screen_view_observer.dart';
import '../services/service_factory.dart';
import '../services/session_cache.dart';
import '../services/student_info_service.dart';
import '../theme/ui_colors.dart';
import '../utils/time_format.dart';
import '../utils/current_semester.dart';
import '../utils/school_break.dart';
import '../utils/weekday_labels.dart';
import 'cafeteria/cafeteria_screen.dart';
import 'cafeteria/models/cafeteria_menu.dart';
import 'cafeteria/models/dishes.dart';
import 'calendar/calendar_screen.dart';
import 'collection_screen.dart';
import 'home/home_colors.dart';
import 'home/home_enums.dart';
import 'home/widgets/class_sheet.dart';
import 'home/widgets/class_text.dart';
import 'home/widgets/home_bottom_nav.dart';
import 'home/widgets/upcoming_events.dart';
import 'home/widgets/home_object.dart';
import 'home/widgets/home_view.dart';
import 'home/widgets/my_info_dialog.dart';
import 'campus_map/campus_map_screen.dart';
import 'campus_map/models/route_classes.dart';
import 'campus_map/models/room_building.dart';
import 'login_screen.dart';
import 'notice/notice_screen.dart';
import 'search/app_features.dart';
import 'search/search_screen.dart';
import 'terms_detail_screen.dart';
import 'timetable/models/planned_course.dart';
import 'timetable/services/class_reminder_planner.dart';
import 'timetable/services/saved_timetable_storage.dart';
import 'timetable/services/class_reminder_settings.dart';
import 'timetable/syllabus_screen.dart';
import 'timetable/timetable_screen.dart';
import 'timetable/widgets/course_remove_dialog.dart';

/// "우진이의 하루" 홈 화면.
///
/// 이번 주 날짜 아래에 큰 칸 하나(다음 수업, 방학에는 남은 날)와 작은 칸 두 개(오늘
/// 학식, 챙길 일정)만 둔다. 나머지 기능은 다른 탭에 있다.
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

  /// 테스트용. 위쪽 공지 칸이 읽는 공지를 가짜로 바꾼다.
  final NoticeServiceBase? noticeService;

  /// 테스트용. 방학·계절학기 기간을 읽는 학사일정과 강의시간 알림을 가짜로 바꾼다.
  final AcademicScheduleServiceBase? scheduleService;
  final NotificationService? notificationService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final NoticeWatcher _noticeWatcher;

  /// 공지사항 화면에서 아직 보지 않은 새 공지가 있으면 종 아이콘에 점을 띄운다.
  bool _hasNewNotice = false;

  /// 앱을 열 때의 새 공지 확인. 위쪽 공지 칸은 이게 끝난 뒤 공지를 읽어, 같은
  /// 목록을 학교에 두 번 묻지 않는다.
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
    _loadTodayClasses();
    _loadStudentInfo();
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
    setState(() {
      // 시간표를 받은 뒤 날짜가 바뀌었으면(자정을 넘김) 오늘 수업을 새로 만든다.
      if (_todayDate != null && _todayDate != today) {
        _todayClasses = todayClasses(courses: _enrolledCourses, now: now);
        _todayDate = today;
        _meal = null;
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
  /// 캐싱한다. 다이얼로그를 열 때마다 다시
  /// 불러오지 않는 이유는, 이 정보가 세션 동안 바뀌지 않는 정적인 값이고
  /// (계속 바뀌는 데이터가 아니다), 아바타 메뉴를 여러 번 열어도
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
    _loadMeal();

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

  /// 오늘 학생식당 메뉴. 아직 모르거나 쉬는 날이면 null.
  DailyCafeteriaMenu? _meal;

  /// 학생식당 한 곳만 읽는다. 한 주치를 기기에 저장해 두므로 보통 한 주에 한 번만
  /// 학교에 묻는다. 식당이 쉬는 주말에는 묻지 않는다.
  Future<void> _loadMeal() async {
    final today = _now();
    if (today.weekday > DateTime.friday) return;
    try {
      final menu = await (widget.cafeteriaMenuService ?? CafeteriaMenuService())
          .fetchMenu(today);
      if (mounted && DateUtils.isSameDay(today, _now())) {
        setState(() => _meal = menu);
      }
    } catch (e) {
      debugPrint('[Home] 오늘 학식 조회 실패: $e');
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
    _syncClassReminders(courses);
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

  /// 앱을 열 때마다(날짜가 바뀌었을 때도) 강의시간 알림을 다시 채운다. 알림은
  /// 다음 달 말까지 수업이 있는 날에만 예약해서, 앱을 열지 않아도 방학에는 울리지
  /// 않는다. 꺼 두었으면 건드리지 않는다. [courses]는 지금 듣는 과목이다.
  Future<void> _syncClassReminders(List<CourseCatalogItem> courses) async {
    final onBreak = _break != null;
    try {
      if (!await ClassReminderSettings().isEnabled()) return;
      final now = _now();
      final schedule = [..._schedule, ...await _nextMonthSchedule(now)];
      List<PlannedCourse> planned(List<CourseCatalogItem> items) =>
          items.map(PlannedCourse.fromCatalogItem).toList();
      final term = estimateCurrentSemester(now);
      // 시간표 화면처럼 "먼저 보기"로 정한 시간표가 있으면 그것을 따른다.
      var termCourses = (await SavedTimetableStorage().loadPreferred(
        year: term.year,
        semester: term.semester,
      ))?.courses;
      if (termCourses == null && !onBreak) termCourses = planned(courses);
      // 개강이 다음 달 안이면 첫 수업부터 울리게 새 학기 시간표를 미리 받는다.
      if (termCourses == null && hasTermDayAhead(schedule, now)) {
        final next = await SessionCache.getMyTimetable(
          _myTimetableService,
          year: term.year,
          semester: term.semester,
          jsessionId: widget.jsessionId!,
          wmonid: widget.wmonid!,
          userId2: widget.userId2!,
        );
        termCourses = planned(next.courses);
      }
      termCourses ??= const [];
      // 학기 중에 빈 시간표가 오면 예약해 둔 알림을 지우지 않는다.
      if (!onBreak && termCourses.isEmpty) return;
      await rescheduleClassReminders(
        widget.notificationService ?? NotificationService.instance,
        planClassReminders(
          term: termCourses,
          seasonal: onBreak ? planned(courses) : const [],
          schedule: schedule,
          now: now,
        ),
      );
    } catch (e) {
      debugPrint('[Home] 강의시간 알림 바꾸기 실패: $e');
    }
  }

  /// 다음 달 학사일정. 저장된 것이 없을 때만 학교에 묻고, 못 받으면 비워 둔다.
  Future<List<AcademicScheduleItem>> _nextMonthSchedule(DateTime now) async {
    final month = DateTime(now.year, now.month + 1);
    try {
      return await AcademicScheduleService.readSaved(month.year, month.month) ??
          await _scheduleService
              .fetchMonth(month.year, month.month)
              .timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('[Home] 다음 달 학사일정 읽기 실패: $e');
      return const [];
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
  /// 위쪽 공지 칸에 보여 줄 최근 공지.
  Future<List<NoticeItem>> _loadNotices() async {
    await _firstNoticeCheck;
    return loadHomeNotices(widget.noticeService ?? ServiceFactory.notice());
  }

  Future<void> _openNotice() async {
    setState(() => _hasNewNotice = false);
    await Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.notice),
        builder: (_) => NoticeScreen(watcher: _noticeWatcher),
      ),
    );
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

  /// 챙길 것을 다시 읽게 할 때 올린다(그 목록의 key로 쓴다).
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

  /// 지금 듣고 있거나 다음에 들을 수업의 순서. 오늘 남은 수업이 없거나 공휴일이면 -1.
  int _nextClass(DateTime now) => holidayOn(_schedule, now) != null
      ? -1
      : _todayClasses.indexWhere(
          (c) => c.slot.endMinutes > now.hour * 60 + now.minute,
        );

  /// 지금 듣거나 다음에 들을 수업.
  Widget _classView(int index, DateTime now, List<UpcomingEvent> events) {
    final item = _todayClasses[index];
    final nowMinutes = now.hour * 60 + now.minute;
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
    return WalkMinutes(
      origin: origin,
      destination: destination,
      builder: (context, walk) => _view(
        now,
        classHero(
          item: item,
          room: room,
          nowMinutes: nowMinutes,
          building: destination,
          walk: walk,
          seasonal: _break != null,
          first: index == 0,
          // 한 시간 넘게 비었고 아직 여유가 있으면 공강이라고 알려 준다.
          freePeriod:
              before != null &&
              item.slot.startMinutes - before.slot.endMinutes >= 60 &&
              item.slot.startMinutes - nowMinutes > 30,
          onDirections: directions,
          onTap: () => showClassSheet(
            context,
            item: item,
            room: room,
            nowMinutes: nowMinutes,
            origin: origin,
            destination: destination,
            onDirectionsTap: directions,
            onTimetableTap: _openTimetable,
            onSyllabusTap: () => _openSyllabus(item.course),
          ),
        ),
        events,
      ),
    );
  }

  Widget _view(DateTime now, HomeHero hero, List<UpcomingEvent> events) =>
      HomeView(
        now: now,
        hero: hero,
        tiles: _tiles(now, events, hero.object),
        onDateTap: _openCalendar,
        banner: HomeNoticeBanner(
          load: _loadNotices,
          today: now,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        ),
        hasNewNotice: _hasNewNotice,
        onNoticeTap: _openNotice,
      );

  /// 작은 칸 두 개. 오늘 먹을 학식이 있으면 왼쪽에 놓고, 나머지는 챙길 일정으로
  /// 채운다.
  (HomeTile, HomeTile) _tiles(
    DateTime now,
    List<UpcomingEvent> events,
    HomeObject heroObject,
  ) {
    // 한 화면에 같은 그림이 두 번 나오지 않게 한다.
    final used = {heroObject};
    HomeObject objectFor(String title) {
      final object = HomeObject.forEvent(title, used: used);
      used.add(object);
      return object;
    }

    final meal = _mealTile(now);
    final tiles = [
      ?meal,
      for (final g in groupUpcoming(events, now, slots: meal == null ? 2 : 1))
        HomeTile(
          label: g.label,
          title: g.title,
          more: g.more,
          object: objectFor(g.title),
          onTap: _openCalendar,
        ),
    ];
    if (tiles.length < 2) {
      tiles.add(
        HomeTile(
          label: '다가오는 일정',
          title: '일정이 없어요',
          object: HomeObject.party,
          onTap: _openCalendar,
        ),
      );
    }
    if (tiles.length < 2) {
      tiles.insert(
        0,
        HomeTile(
          label: '학식',
          title: '메뉴 보기',
          object: HomeObject.rice,
          onTap: _openCafeteria,
        ),
      );
    }
    return (tiles[0], tiles[1]);
  }

  /// 오늘 점심, 점심때가 지나면 저녁의 대표 메뉴. 먹을 것이 없으면 null.
  HomeTile? _mealTile(DateTime now) {
    if (now.hour >= dinnerEndHour) return null;
    final meal = mealAt(now) == CafeteriaMeal.dinner
        ? CafeteriaMeal.dinner
        : CafeteriaMeal.lunch;
    final items = _meal?.itemsFor(meal).where((i) => !isHolidayNotice(i));
    if (items == null || items.isEmpty) return null;
    final dish = mainDishes(items.first.dishes).first;
    return HomeTile(
      label: '오늘 ${meal.label} 학식',
      title: dish,
      object: HomeObject.forDish(dish),
      onTap: _openCafeteria,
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

  void _retryTimetable() {
    setState(() => _timetableLoaded = false);
    _loadTodayClasses();
  }

  /// 오늘 들을 수업이 더 없거나, 아직 모를 때.
  Widget _dayView(DateTime now, List<UpcomingEvent> events) {
    final vacation =
        _break != null && _todayClassesKnown && _enrolledCourses.isEmpty;
    if (vacation) return _view(now, _vacationHero(now), events);
    if (!_timetableLoaded || !_todayClassesKnown) {
      return _view(
        now,
        HomeHero(
          title: _timetableLoaded ? '시간표를 못 불러왔어요' : '시간표를 불러오고 있어요',
          detail: _timetableLoaded ? null : '잠시만 기다려 주세요',
          object: HomeObject.calendar,
          onTap: _openTimetable,
          action: _timetableLoaded && widget.userId2 != null ? '다시 불러오기' : null,
          actionIcon: Icons.refresh_rounded,
          onAction: _retryTimetable,
        ),
        events,
      );
    }
    final hero = _restHero(now);
    // 큰 칸이 이미 말한 공휴일과 방학은 작은 칸에서 뺀다.
    final holiday = holidayOn(_schedule, now);
    final toVacation =
        hero.object == HomeObject.beach || hero.object == HomeObject.snowman;
    return _view(now, hero, [
      for (final e in events)
        if (e.title != holiday && !(toVacation && isBreakPeriod(e.title))) e,
    ]);
  }

  /// 오늘 남은 수업이 없을 때. 다음 수업을, 없으면 방학까지 남은 날을 알려 준다.
  HomeHero _restHero(DateTime now) {
    if (_enrolledCourses.isEmpty) {
      return HomeHero(
        title: '수강신청한 과목이 없어요',
        detail: '수강신청을 하면 여기에 다음 수업이 나와요',
        object: HomeObject.calendar,
        onTap: _openTimetable,
        action: '시간표 보기',
        actionIcon: Icons.calendar_today_rounded,
      );
    }
    final holiday = holidayOn(_schedule, now);
    final done = holiday == null && _todayClasses.isNotEmpty;
    final object = done ? HomeObject.house : HomeObject.couch;
    final next = _nextDay(now);
    if (next == null) {
      // 계절학기의 마지막 수업이 끝났으면 남은 방학을 보여 준다.
      if (_break != null) return _vacationHero(now);
      if (nextVacation(_schedule, now) case final vacation?) {
        final left = _daysTo(vacation.start, now);
        return HomeHero(
          label: '${vacation.summer ? '여름방학' : '겨울방학'}까지 남은 날',
          title: '$left일 남았어요',
          count: (left, '일'),
          detail: '${vacation.start.month}월 ${vacation.start.day}일에 시작해요',
          object: vacation.summer ? HomeObject.beach : HomeObject.snowman,
          onTap: _openCalendar,
        );
      }
    }
    return HomeHero(
      label: next == null
          ? holiday
          : holiday != null
          ? '오늘은 휴일($holiday)이에요. 다음 수업은'
          : done
          ? '오늘 수업은 끝났어요. 다음 수업은'
          : '오늘은 수업이 없어요. 다음 수업은',
      title: next?.when ?? (done ? '오늘 수업은 끝났어요' : '오늘은 수업이 없어요'),
      detail: [?next?.course, ?next?.place].join(', '),
      object: object,
      onTap: _openTimetable,
      action: next?.building == null ? '시간표 보기' : '강의실 길찾기',
      actionIcon: next?.building == null
          ? Icons.calendar_today_rounded
          : Icons.near_me_rounded,
      onAction: next?.building == null
          ? null
          : () => _openCampusMap(destination: next!.building),
    );
  }

  static int _daysTo(DateTime date, DateTime now) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

  HomeHero _vacationHero(DateTime now) {
    final summer = _break!.isSummer;
    final season = summer ? '여름방학' : '겨울방학';
    final vacation = vacationOn(_schedule, now);
    final left = vacation == null ? null : _daysTo(vacation.end, now);
    return HomeHero(
      label: switch (left) {
        null => null,
        0 => season,
        _ => '$season 남은 날',
      },
      count: left == null || left == 0 ? null : (left, '일'),
      title: switch (left) {
        null => season,
        0 => '오늘이 방학 마지막 날',
        _ => '$left일 남았어요',
      },
      period: vacation == null || left == null
          ? null
          : (
              passed: 1 - left / (left - _daysTo(vacation.start, now) + 1),
              start: '${vacation.start.month}월 ${vacation.start.day}일 시작',
              end: '${vacation.end.month}월 ${vacation.end.day}일 끝',
            ),
      object: summer ? HomeObject.beach : HomeObject.snowman,
      onTap: _openCalendar,
    );
  }

  /// 다음 수업일의 첫 수업("내일 10시 45분", "경제학 원론", "공다B 412호"). 모르면 null.
  ({String when, String course, String? place, String? building})? _nextDay(
    DateTime now,
  ) {
    var from = now;
    late UpcomingClass next;
    late DateTime date;
    // 공휴일에 걸린 수업은 건너뛴다. 연휴가 아무리 길어도 한 주 안에 끝난다.
    for (var tries = 0; ; tries++) {
      final found = nextClassAfterToday(courses: _enrolledCourses, now: from);
      if (found == null || tries > 7) return null;
      next = found;
      final ahead =
          (Weekday.values.indexOf(next.day) + 1 - from.weekday - 1) % 7 + 1;
      date = DateTime(from.year, from.month, from.day + ahead);
      if (holidayOn(_schedule, date) == null) break;
      from = date;
    }
    final daysAhead = _daysTo(date, now);
    // 종강 직전이면 그 요일은 이미 방학이라 알려 주지 않는다.
    if (schoolBreakOn(_schedule, date)?.kind != _break?.kind) return null;
    final weekday = '${weekdayLabelsMonFirst[date.weekday - 1]}요일';
    final label = switch (daysAhead) {
      1 => '내일',
      > 7 => '${date.month}월 ${date.day}일',
      _ => weekday,
    };
    final room = shortRoom(roomForSlot((course: next.course, slot: next.slot)));
    final building = buildingForRoom(room);
    return (
      place: placeLabel(room, building)?.split(', ').first,
      building: building?.name,
      when: '$label ${koreanTime(next.slot.startMinutes)}',
      course: next.course.courseName,
    );
  }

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
        // 일정 화면에서 돌아오면 다시 읽는다.
        body: UpcomingEvents(
          key: ValueKey(_eventRowVersion),
          now: now,
          schedule: _scheduleService,
          builder: (context, events) {
            final next = _nextClass(now);
            return next < 0
                ? _dayView(now, events)
                : _classView(next, now, events);
          },
        ),
      ),
    );
  }
}
