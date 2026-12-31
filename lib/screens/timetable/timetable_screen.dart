import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;

import '../../services/screen_view_observer.dart';
import '../../theme/app_colors.dart';
import '../../theme/ui_colors.dart';
import '../../utils/current_semester.dart';
import '../../services/class_schedule_parser.dart';
import '../../services/course_catalog_service.dart';
import '../../services/graduation_credit_service.dart';
import '../../services/department_codes.dart';
import '../../services/my_timetable_service.dart';
import '../../services/notification_service.dart';
import '../../services/service_factory.dart';
import '../../services/session_cache.dart';
import '../../services/student_info_service.dart';
import '../../services/syllabus_service.dart';
import '../../utils/time_format.dart';
import '../../utils/weekday_labels.dart';
import '../../widgets/app_card.dart';
import '../../widgets/pressable.dart';
import '../../widgets/top_banner.dart';
import '../../widgets/woojin_notice.dart';
import '../campus_map/campus_map_screen.dart';
import '../graduation/graduation_credit_screen.dart';
import '../home/widgets/home_bottom_nav.dart';
import 'ai_recommend/ai_recommend_result_screen.dart';
import 'ai_recommend/ai_recommend_wizard_screen.dart';
import 'course_filters.dart';
import 'models/ai_recommend_answers.dart';
import 'grid_layout.dart';
import 'models/planned_course.dart';
import 'models/saved_timetable.dart';
import 'services/ai_recommend_service.dart';
import 'services/class_reminder_planner.dart';
import 'services/class_reminder_settings.dart';
import 'services/saved_timetable_storage.dart';
import 'syllabus_screen.dart';
import 'saved_timetables_screen.dart';
import 'timetable_colors.dart';
import 'widgets/class_reminder_sheet.dart';
import 'widgets/course_add_panel.dart';
import 'widgets/course_detail_dialog.dart';
import 'widgets/course_remove_dialog.dart';
import 'widgets/course_result_card.dart';
import 'widgets/course_result_tile.dart';
import 'widgets/my_timetable_status_bar.dart';
import 'widgets/quick_actions_row.dart';
import 'widgets/save_timetable_dialog.dart';
import 'widgets/search_panel.dart';
import 'widgets/timetable_grid.dart';
import 'widgets/timetable_header.dart';
import 'widgets/timetable_notice_dialog.dart';
import 'widgets/timetable_edit_bar.dart';
import 'widgets/timetable_footer.dart';
import 'widgets/timetable_top_bar.dart';

part 'timetable_session_mixin.dart';
part 'timetable_data_loading_mixin.dart';
part 'timetable_course_mixin.dart';
part 'timetable_semester_mixin.dart';
part 'timetable_save_load_mixin.dart';
part 'timetable_grid_resize_mixin.dart';
part 'timetable_reminder_mixin.dart';

/// "시간표 짜기" 화면. 홈 화면의 "시간표를 짜볼까요?" 추천 카드에서 진입한다.
///
/// 세션 쿠키(jsessionId/wmonid/userId2)는 로그인 흐름을 통해 그대로 전달받되,
/// 셋 중 하나라도 없으면(세션 없음) 크래시 없이 "불러올 수 없음" 상태로
/// 방어적으로 처리한다(home_screen.dart와 동일한 원칙).
class TimetableScreen extends StatefulWidget {
  const TimetableScreen({
    super.key,
    this.jsessionId,
    this.wmonid,
    this.userId2,
    this.courseCatalogService,
    this.myTimetableService,
    this.syllabusService,
    this.studentInfoService,
    this.savedTimetableStorage,
    this.notificationService,
    this.classReminderSettings,
    this.now,
    this.onTabTap,
    this.graduationCreditService,
  });

  final String? jsessionId;
  final String? wmonid;
  final String? userId2;

  /// 테스트에서 mock 주입용. [HomeScreen]과 동일한 패턴.
  final CourseCatalogServiceBase? courseCatalogService;
  final MyTimetableServiceBase? myTimetableService;
  final SyllabusServiceBase? syllabusService;

  /// 자동 생성이 내 학과·학년을 읽을 때 쓴다(없으면 실제 서비스).
  final StudentInfoServiceBase? studentInfoService;
  final SavedTimetableStorage? savedTimetableStorage;
  final NotificationService? notificationService;
  final ClassReminderSettings? classReminderSettings;
  final DateTime Function()? now;

  /// 맨 아래 "전체 학점 52 / 128"을 읽을 때 쓴다(없으면 실제 서비스).
  final GraduationCreditServiceBase? graduationCreditService;

  /// 하단 탭 바를 눌렀을 때 호출된다(홈이 그 탭 화면으로 바꿔 준다). 없으면 이전
  /// 화면으로 돌아가기만 한다.
  final ValueChanged<int>? onTabTap;

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen>
    with
        TimetableSessionMixin,
        TimetableDataLoadingMixin,
        TimetableCourseMixin,
        TimetableSemesterMixin,
        TimetableSaveLoadMixin,
        TimetableGridResizeMixin,
        TimetableReminderMixin,
        SingleTickerProviderStateMixin {
  // 과목 추가 패널이 아래에서 미끄러져 올라오고 내려가게 하는 애니메이션.
  // 닫히는 동안에도 패널을 남겨 두었다가, 다 내려간 뒤에 탭 바를 다시 보인다.
  late final AnimationController _addPanelController =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 340),
        reverseDuration: const Duration(milliseconds: 240),
      )..addStatusListener((_) {
        if (mounted) setState(() {});
      });
  late final Animation<Offset> _addPanelOffset =
      Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _addPanelController,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        ),
      );

  bool get _addPanelShown => _addPanelOpen || !_addPanelController.isDismissed;

  /// 상단을 시안(Figma 2152-1429)처럼 "시간표 [학기 칩] ✏️ ⋮" 한 줄로 쓸지
  /// (사용자 결정 2026-11-16). false면 예전 [TimetableHeader]다(안 쓰지만
  /// 지우지 않고 남겨 둔다).
  static const bool _useFigmaTopBar = true;

  /// 졸업학점 현황의 전체 이수 학점·졸업 기준 학점. 못 받으면 null이고, 맨 아래
  /// 학점 줄에서 "전체 학점" 부분만 빠진다.
  int? _earnedTotalCredits;
  int? _requiredTotalCredits;

  Future<void> _loadTotalCredits() async {
    final userId2 = widget.userId2;
    if (userId2 == null) return;
    try {
      final summary =
          await (widget.graduationCreditService ?? GraduationCreditService())
              .fetchSummary(userId2: userId2);
      if (!mounted) return;
      setState(() {
        _earnedTotalCredits = summary.totalEarned;
        _requiredTotalCredits = summary.totalRequired;
      });
    } catch (e) {
      debugPrint('[Timetable] 전체 학점을 못 받았어요: $e');
    }
  }

  /// 햄버거를 눌렀을 때 예전 ⋮ 메뉴 시트(불러오기·자동 생성·저장·저장 목록)를
  /// 띄울지. 지금은 저장한 시간표 목록을 바로 연다(안 쓰지만 남겨 둔다).
  static const bool _useMoreMenu = false;

  /// "시간표 만들기" 편집 화면인지(과목 추가 시트가 열려 있음, 새 상단에서만).
  bool get _editMode => _useFigmaTopBar && _addPanelOpen;

  /// 시트가 멈추는 높이(화면 높이 비율, 낮은 것부터). 피드백 반영
  /// (2026-11-16): 15%·25%·50%·90%. 예전 시안(2272-18343)은 30%·61% 두 단계.
  static const List<double> _sheetStops = [0.15, 0.25, 0.5, 0.9];
  static const double _sheetMinFraction = 0.15;
  static const double _sheetMaxFraction = 0.9;

  /// 시간표 만들기를 열 때(과목 블록을 눌러 열 때도) 시트 높이.
  static const double _sheetStartFraction = 0.25;

  /// 시트 높이. 끄는 동안 매 프레임 바뀌므로 화면 전체(setState) 대신 시트
  /// 크기만 다시 잡게 따로 알린다. 격자 높이는 시트 최소 높이만 쓰므로 영향이 없다.
  final _sheetFractionNotifier = ValueNotifier<double>(_sheetStartFraction);
  double get _sheetFraction => _sheetFractionNotifier.value;
  set _sheetFraction(double value) => _sheetFractionNotifier.value = value;

  void _onSheetDragUpdate(double dy) {
    final h = MediaQuery.sizeOf(context).height;
    _sheetFraction = (_sheetFraction - dy / h).clamp(
      _sheetMinFraction,
      _sheetMaxFraction,
    );
  }

  /// 펼친 과목 줄(담기·강의계획서 버튼 포함).
  final _expandedTileKey = GlobalKey();

  /// 시트가 낮으면(15%·25%) 펼친 과목의 버튼이 목록 아래로 밀려 안 보여서,
  /// 펼친 줄 아래 끝이 보이게 목록을 살짝 올린다.
  void _revealExpandedTile() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tile = _expandedTileKey.currentContext;
      if (!mounted || tile == null) return;
      Scrollable.ensureVisible(
        tile,
        duration: const Duration(milliseconds: 200),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  /// 손을 떼면 가장 가까운 멈춤 높이에 붙인다. 빠르게 튕기면(초당 300 넘게)
  /// 그 방향의 다음 멈춤 높이로 간다.
  void _onSheetDragEnd(double velocity) {
    final current = _sheetFraction;
    double target;
    if (velocity < -300) {
      target = _sheetStops.firstWhere(
        (s) => s > current + 0.01,
        orElse: () => _sheetStops.last,
      );
    } else if (velocity > 300) {
      target = _sheetStops.lastWhere(
        (s) => s < current - 0.01,
        orElse: () => _sheetStops.first,
      );
    } else {
      target = _sheetStops.reduce(
        (a, b) => (a - current).abs() <= (b - current).abs() ? a : b,
      );
    }
    _sheetFraction = target;
  }

  String get _creditsText {
    final credits = _totalCredits;
    return credits == credits.roundToDouble()
        ? credits.toInt().toString()
        : credits.toString();
  }

  /// ⋮ 메뉴를 열고 고른 일을 한다.
  Future<void> _openMoreMenu() async {
    final action = await showTimetableMoreSheet(
      context,
      showLoadMine: !_catalogNotReady,
      savedCount: _savedCount,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case TimetableMoreAction.loadMine:
        await _loadMyTimetable(announce: true);
      case TimetableMoreAction.autoFill:
        _openAiRecommendWizard();
      case TimetableMoreAction.save:
        await _openSaveDialog();
      case TimetableMoreAction.savedList:
        await _openSavedList();
    }
  }

  /// 시간표 대신 가운데에 보여 줄 안내. 시간표를 보여 줄 수 있으면 null.
  Widget? _gridNotice(DateTime now) {
    if (!_useFigmaTopBar || _addPanelOpen || _pendingSlot != null) return null;
    if (_confirmedCourses.isEmpty) {
      if (_myTimetableLoading) {
        return const WoojinNotice(title: '시간표를 불러오는 중이에요', loading: true);
      }
      if (_myTimetableStatus == MyTimetableStatus.failed) {
        return WoojinNotice(
          title: '내 시간표를 불러오지 못했어요.',
          detail: '잠시 뒤 다시 시도해 주세요.',
          buttonLabel: '다시 시도',
          onTap: _loadMyTimetable,
          secondLabel: '직접 만들기',
          secondKey: const ValueKey('timetable-create'),
          onSecondTap: () => _setAddPanelOpen(true),
        );
      }
      return WoojinNotice(
        title: _myTimetableStatus == MyTimetableStatus.empty
            ? '$_semesterWord에 수강신청한 과목이 없어요.'
            : '아직 시간표가 없어요',
        detail: '듣고 싶은 과목을 골라 만들어 보세요.',
        buttonLabel: '시간표 만들기',
        buttonKey: const ValueKey('timetable-create'),
        onTap: () => _setAddPanelOpen(true),
      );
    }
    if (_showsTodayOnly && _slotsOn(now.weekday).isEmpty) {
      return WoojinNotice(title: '오늘은 쉬는 날이에요', detail: _nextClassText(now));
    }
    return null;
  }

  /// [weekday](월=1~일=7)에 있는 수업들을 이른 순서로.
  List<(PlannedCourse, ClassTimeSlot)> _slotsOn(int weekday) => [
    for (final course in _confirmedCourses)
      for (final slot in parseRawSchedule(course.rawSchedule))
        if (slot.day == Weekday.values[weekday - 1]) (course, slot),
  ]..sort((a, b) => a.$2.startMinutes.compareTo(b.$2.startMinutes));

  /// 다음에 수업이 있는 날의 첫 수업: "월요일 오후 3시에 데이터 이해 수업이 있어요".
  String? _nextClassText(DateTime now) {
    for (var ahead = 1; ahead <= 7; ahead++) {
      final weekday = (now.weekday - 1 + ahead) % 7 + 1;
      final slots = _slotsOn(weekday);
      if (slots.isEmpty) continue;
      final (course, slot) = slots.first;
      final day = ahead == 1 ? '내일' : '${weekdayLabelsMonFirst[weekday - 1]}요일';
      return '$day ${koreanTime(slot.startMinutes)}에 '
          '${course.courseName} 수업이 있어요';
    }
    return null;
  }

  /// "오늘" 보기인지(기본은 한 주).
  bool _todayOnly = false;

  /// 지금 "오늘" 보기로 그리는지. 방학이나 다른 학기에서는 늘 한 주를 보여 준다.
  bool get _showsTodayOnly => _todayOnly && !_addPanelOpen && _showsNow;

  /// 처음 한 번, 수업이 없는 이른 시각을 건너뛴 자리에서 보여 주려고 기억해 둔
  /// 과목 목록. 같은 목록이면 다시 옮기지 않는다.
  List<PlannedCourse>? _scrolledFor;
  double _scrolledHeight = 0;

  /// 첫 수업이 9시 뒤면 8시 칸을 건너뛰고, 그래도 늦은 수업이 화면 밖이면 첫
  /// 수업 시각까지 내린다.
  void _scrollToFirstClass(double viewportHeight) {
    final courses = _confirmedCourses;
    // 편집 중에 과목을 담거나 뺄 때는 보던 자리를 그대로 둔다.
    bool done() =>
        (identical(_scrolledFor, courses) &&
            (_scrolledHeight - viewportHeight).abs() < 1) ||
        (_addPanelOpen && _scrolledFor != null);
    if (done()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_gridScroll.hasClients || done()) return;
      _scrolledFor = courses;
      _scrolledHeight = viewportHeight;
      final layouts = buildBlockLayouts(courses, weekdays: Weekday.values);
      if (layouts.isEmpty) return;
      final first = layouts.map((l) => l.startMinutes).reduce(math.min) ~/ 60;
      final end = layouts.map((l) => l.endMinutes).reduce(math.max);
      final row = _addPanelOpen
          ? gridHourRowHeightOf(context)
          : fittedHourRowHeight(
              context,
              courses,
              _gridScroll.position.viewportDimension,
            );
      double y(num hour) => (hour - gridStartHour) * row;
      final position = _gridScroll.position;
      final morning = y(math.min(first, 9));
      final evening = y(end / 60) - position.viewportDimension + gridEndGap;
      position.jumpTo(
        math
            .max(morning, math.min(y(first), evening))
            .clamp(0, position.maxScrollExtent)
            .toDouble(),
      );
    });
  }

  /// 이번 학기 수업이 지금 진행되는 때인지. 방학에는 지금 시각 줄과 오늘 안내를
  /// 숨긴다.
  bool get _showsNow =>
      _isViewingCurrentSemester && SessionCache.breakCourses == null;

  /// 전환 버튼 옆 안내: "다음 수업은 오후 1시 30분이에요". 보여 줄 때가 아니면 null.
  String? _todayMessage(DateTime now) {
    if (_isViewingCurrentSemester &&
        !_showsNow &&
        _confirmedCourses.isNotEmpty) {
      return '지금은 방학이에요';
    }
    if (!_showsNow || _confirmedCourses.isEmpty) return null;
    final slots = _slotsOn(now.weekday);
    if (slots.isEmpty) return '오늘은 수업이 없어요';
    final minutes = now.hour * 60 + now.minute;
    for (final (_, slot) in slots) {
      if (minutes < slot.startMinutes) {
        return '다음 수업은 ${koreanTime(slot.startMinutes)}이에요';
      }
      if (minutes < slot.endMinutes) {
        return '지금 수업은 ${koreanTime(slot.endMinutes)}에 끝나요';
      }
    }
    return '오늘 수업은 다 끝났어요';
  }

  /// 시간표 격자. 보여 줄 시간표가 없으면 같은 자리에 [_gridNotice]를 띄운다.
  Widget _gridOrNotice(DateTime now, double viewportHeight) {
    final notice = _gridNotice(now);
    if (notice != null) {
      return SizedBox(
        height: viewportHeight,
        width: double.infinity,
        child: Center(child: SingleChildScrollView(child: notice)),
      );
    }
    _scrollToFirstClass(viewportHeight);
    return TimetableGrid(
      courses: _confirmedCourses,
      pendingSlot: _pendingSlot,
      onEmptyCellTap: _readOnlyNote != null ? (_, _) {} : _onEmptyCellTap,
      onCourseTap: (course) => _onGridCourseTap(course.toCatalogItem()),
      today: _showsNow ? Weekday.values[now.weekday - 1] : null,
      viewportHeight: viewportHeight,
      onCourseRemove: _editMode ? _confirmRemoveCourse : null,
      previewCourse: _gridPreviewCourse,
      previewConflicts: _gridPreviewConflicts,
      scrollController: _gridScroll,
      fitClasses: _useFigmaTopBar && !_addPanelOpen,
      onlyDay: _showsTodayOnly ? Weekday.values[now.weekday - 1] : null,
      now: _showsNow && !_editMode ? _now : null,
    );
  }

  /// 맨 아래 학점 줄. 누르면 졸업 학점 화면이 열린다.
  Widget _bottomBar() {
    final userId2 = widget.userId2;
    // 방학이나 다른 학기를 볼 때는 "이번 학기" 대신 몇 학기인지 적는다.
    final semester = _showsNow ? '이번 학기' : '$_semester학기';
    return TimetableFooter(
      semesterCredits: _confirmedCourses.isEmpty
          ? null
          : '$semester $_creditsText학점',
      earned: _earnedTotalCredits,
      required: _requiredTotalCredits,
      onTap: userId2 == null
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: ScreenNames.graduation),
                builder: (_) => GraduationCreditScreen(
                  userId2: userId2,
                  service: widget.graduationCreditService,
                ),
              ),
            ),
    );
  }

  void _setAddPanelOpen(bool open) {
    final wasOpen = _addPanelOpen;
    setState(() {
      _addPanelOpen = open;
      if (open != wasOpen) _scrolledFor = null;
      if (open) {
        _sheetFraction = _sheetStartFraction;
        if (!wasOpen) _editStartCourses = _confirmedCourses;
      }
      if (!open) {
        _pinnedCourse = null;
        _expandedCourseKey = null;
        _previewCourse = null;
      }
    });
    open ? _addPanelController.forward() : _addPanelController.reverse();
    if (open && !wasOpen) {
      _loadElectiveAreas();
      _loadMyDepartment();
    }
  }

  /// "시간표 만들기" 화면을 연 뒤 과목을 담거나 뺐는지(순서는 따지지 않음).
  bool get _hasUnsavedEdits {
    final before = _editStartCourses.map((c) => c.key).toSet();
    final now = _confirmedCourses.map((c) => c.key).toSet();
    return before.length != now.length || !before.containsAll(now);
  }

  /// "시간표 만들기" 화면의 뒤로가기. 바뀐 게 있으면 시안의 확인창
  /// (AppConfirmModal "작성 중인 내용이 있어요")을 띄우고, "나가기"를 고르면
  /// 연 때의 과목 목록으로 되돌린 뒤 닫는다(2026-11-16).
  Future<void> _onEditBack() async {
    if (_hasUnsavedEdits) {
      final leave = await showAppConfirmModal(
        context,
        title: '작성 중인 내용이 있어요',
        message: '지금 나가면 내용이 저장되지 않아요.',
        cancelLabel: '계속 작성',
        confirmLabel: '나가기',
        cancelKey: const ValueKey('edit-leave-cancel'),
        confirmKey: const ValueKey('edit-leave-confirm'),
      );
      if (!leave || !mounted) return;
      setState(() => _confirmedCourses = _editStartCourses);
    }
    _setAddPanelOpen(false);
  }

  @override
  void initState() {
    super.initState();
    _courseCatalogService =
        widget.courseCatalogService ?? ServiceFactory.courseCatalog();
    _myTimetableService =
        widget.myTimetableService ?? ServiceFactory.myTimetable();
    _savedTimetableStorage =
        widget.savedTimetableStorage ?? SavedTimetableStorage();
    _now = widget.now ?? DateTime.now;

    final current = estimateCurrentSemester(_now());
    _year = current.year;
    _semester = current.semester;

    _loadSavedCount();
    _loadReminderSetting();
    if (_useFigmaTopBar) _loadTotalCredits();
    if (_hasSession) {
      _loadCatalog();
    }
    _loadInitialTimetable();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _addPanelController.dispose();
    _resultsScroll.dispose();
    _gridScroll.dispose();
    _disposeReminder();
    _sheetFractionNotifier.dispose();
    super.dispose();
  }

  /// 강의실 건물을 고른 채로 캠퍼스 지도를 연다. 과목 강의실 글자([room])
  /// 중 그 건물 강의실은 건물 시트 맨 위에 "찾는 강의실"로 보여 준다.
  void _openBuildingOnMap(String building, String room) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: ScreenNames.campusMap),
        builder: (_) => CampusMapScreen(
          initialSelectedBuilding: building,
          initialRoomCodes: CourseDetailDialog.roomCodesInBuilding(
            room,
            building,
          ),
        ),
      ),
    );
  }

  Future<void> _showCourseDetail(CourseCatalogItem item) async {
    item = _withCatalogEnrollment(item);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      barrierColor: TimetableColors.barrier,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => CourseDetailDialog(
        course: item,
        onViewSyllabus: () {
          Navigator.of(context).pop();
          _openSyllabus(item);
        },
        onShowOnMap: (building) {
          Navigator.of(context).pop();
          _openBuildingOnMap(building, item.room);
        },
      ),
    );
  }

  /// 블록의 "×"를 누르면 "삭제할까요?"를 묻고, 삭제를 누를 때만 뺀다.
  Future<void> _confirmRemoveCourse(PlannedCourse course) async {
    final ok = await showCourseRemoveDialog(context);
    if (!ok || !mounted) return;
    _removeCourse(course);
    // 목록에서 펼쳐 둔 과목의 회색 미리보기가 빈자리에 남아 지운 과목이
    // 남은 것처럼 보이지 않게, 과목을 빼면 펼침·미리보기도 접는다
    // (사용자 요청, 2026-11-26).
    setState(() {
      _expandedCourseKey = null;
      _previewCourse = null;
    });
  }

  /// 시간표에 담긴 과목은 정원·담은 인원·학년이 없을 수 있어서(학교의 내
  /// 시간표 응답에는 없다), 지금 학기 개설과목 목록에 같은 과목·분반이 있으면
  /// 그 값으로 채운다(개설학과 등 나머지는 그대로).
  CourseCatalogItem _withCatalogEnrollment(CourseCatalogItem item) {
    if (item.capacity != 0 && item.targetGrade.trim().isNotEmpty) return item;
    for (final c in _catalog) {
      if (c.courseCode == item.courseCode && c.section == item.section) {
        return item.withEnrollment(
          capacity: item.capacity == 0 ? c.capacity : item.capacity,
          enrolled: item.capacity == 0 ? c.waitlistCount : item.waitlistCount,
          targetGrade: item.targetGrade.trim().isEmpty
              ? c.targetGrade
              : item.targetGrade,
        );
      }
    }
    return item;
  }

  void _openSyllabus(CourseCatalogItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.syllabus),
        builder: (_) => SyllabusScreen(
          course: item,
          year: _year,
          semester: _semester,
          jsessionId: widget.jsessionId,
          wmonid: widget.wmonid,
          userId2: widget.userId2,
          syllabusService: widget.syllabusService,
        ),
      ),
    );
  }

  /// "시간표 만들기" 시트에서 펼쳐 둔 과목(과목코드+분반). 시간표 격자의 과목을
  /// 누르면 그 과목이 시트 맨 위에 펼쳐진 채 나온다(팝업 대신, 2026-11-16).
  String? _expandedCourseKey;
  CourseCatalogItem? _pinnedCourse;

  /// 목록에서 눌러 펼친 과목. 아직 담지 않았으면 격자에 들어갈 자리를 회색으로
  /// 미리 보여 준다(사용자 요청, 2026-11-19).
  CourseCatalogItem? _previewCourse;
  final _gridScroll = ScrollController();

  /// 격자에 그릴 미리보기 과목. 시트가 열려 있고, 그 과목이 지금 펼쳐져 있고,
  /// 아직 담지 않았을 때만.
  /// "담기"를 눌러 겹침 확인창이 떠 있는 동안의 과목. 이때만 겹쳐도 격자에
  /// 자리를 그린다(과목명 없는 회색).
  CourseCatalogItem? _conflictPreviewCourse;

  /// 격자 미리보기가 이미 담은 과목과 겹치는지. 겹치면 과목명 없이 회색 자리만 그려
  /// 겹치는 자리를 알린다(사용자 요청, 2026-11-26).
  bool get _gridPreviewConflicts {
    final item = _conflictPreviewCourse ?? _previewCourse;
    return item != null && _conflictsWith(item).isNotEmpty;
  }

  PlannedCourse? get _gridPreviewCourse {
    final conflicting = _conflictPreviewCourse;
    if (conflicting != null) return PlannedCourse.fromCatalogItem(conflicting);
    final item = _previewCourse;
    if (!_addPanelOpen || item == null) return null;
    if (_expandedCourseKey != _courseKey(item) || _isAdded(item)) return null;
    return PlannedCourse.fromCatalogItem(item);
  }

  /// 목록의 과목 줄을 눌렀을 때 펼치거나 접는다. 시간이 겹쳐도 여기서는 묻지
  /// 않고, "담기"를 누를 때 알림창을 띄운다(사용자 요청, 2026-11-26).
  void _onResultTileTap(CourseCatalogItem item) {
    final key = _courseKey(item);
    if (_expandedCourseKey == key) {
      setState(() {
        _expandedCourseKey = null;
        _previewCourse = null;
      });
      return;
    }
    setState(() {
      _expandedCourseKey = key;
      _previewCourse = item;
    });
    _revealExpandedTile();
    _revealPreviewOnGrid();
  }

  /// 이미 담은 과목 중 [item]과 시간이 겹치는 것(같은 과목의 다른 분반은 담을 때
  /// 어차피 바뀌므로 뺀다).
  List<PlannedCourse> _conflictsWith(CourseCatalogItem item) {
    final slots = parseRawSchedule(item.rawSchedule);
    return _confirmedCourses.where((c) {
      if (c.courseCode == item.courseCode) return false;
      return parseRawSchedule(c.rawSchedule).any(
        (a) => slots.any(
          (b) =>
              a.day == b.day &&
              a.startMinutes < b.endMinutes &&
              b.startMinutes < a.endMinutes,
        ),
      );
    }).toList();
  }

  /// 과목을 담는다. 시간이 겹치는 과목이 있으면 확인창을 띄우고, "확인"이면
  /// 겹치는 기존 과목을 뺀 뒤 담는다. 담았으면 true.
  Future<bool> _addCourseResolvingConflicts(CourseCatalogItem item) async {
    final conflicts = _conflictsWith(item);
    if (conflicts.isNotEmpty) {
      final names = conflicts.map((c) => c.courseName).join(', ');
      // 확인창이 떠 있는 동안 격자에 새 과목 자리를 회색으로 겹쳐
      // 보여 준다(사용자 요청, 2026-11-26).
      setState(() => _conflictPreviewCourse = item);
      _revealPreviewOnGrid();
      final ok = await showCourseConflictDialog(
        context,
        existingNames: names,
        newName: item.courseName,
      );
      if (!mounted) return false;
      setState(() => _conflictPreviewCourse = null);
      if (!ok) return false;
      setState(() {
        final keys = conflicts.map((c) => c.key).toSet();
        _confirmedCourses = _confirmedCourses
            .where((c) => !keys.contains(c.key))
            .toList();
      });
    }
    _addCourse(item);
    return true;
  }

  /// 미리보기 블록이 격자 화면 밖(위·아래)에 있으면 첫 블록이 보이게 격자를
  /// 스크롤한다.
  void _revealPreviewOnGrid() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final preview = _gridPreviewCourse;
      if (!mounted || preview == null || !_gridScroll.hasClients) return;
      final layouts = buildBlockLayouts([preview], weekdays: Weekday.values);
      if (layouts.isEmpty) return;
      final start = layouts.map((l) => l.startMinutes).reduce(math.min);
      final end = layouts
          .where((l) => l.startMinutes == start)
          .map((l) => l.endMinutes)
          .reduce(math.max);
      final rowHeight = gridHourRowHeightOf(context);
      final top = (start - gridStartHour * 60) / 60 * rowHeight;
      final bottom = (end - gridStartHour * 60) / 60 * rowHeight;
      final position = _gridScroll.position;
      final viewTop = position.pixels;
      final viewBottom = viewTop + position.viewportDimension;
      double? target;
      if (top < viewTop) {
        target = top - 8;
      } else if (bottom > viewBottom) {
        target = bottom - position.viewportDimension + 8;
      }
      if (target == null) return;
      _gridScroll.animateTo(
        target.clamp(0, position.maxScrollExtent),
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  final _resultsScroll = ScrollController();

  String _courseKey(CourseCatalogItem item) =>
      '${item.courseCode}-${item.section}';

  bool _isAdded(CourseCatalogItem item) => _confirmedCourses.any(
    (c) => c.courseCode == item.courseCode && c.section == item.section,
  );

  /// 시간표 격자의 과목을 눌렀을 때. 보통은 수업 정보 창을 띄우고(사용자 결정
  /// 2026-12-31), "시간표 만들기"에서는 아래 시트 맨 위에 그 과목을 펼친다.
  void _onGridCourseTap(CourseCatalogItem item) {
    if (!_useFigmaTopBar || !_addPanelOpen) {
      _showCourseDetail(item);
      return;
    }
    item = _withCatalogEnrollment(item);
    setState(() {
      _pinnedCourse = item;
      _expandedCourseKey = _courseKey(item);
      // 시트는 처음 높이로 두고(사용자 요청, 2026-11-16), 목록을 맨 위로 올려
      // 고른 과목이 바로 보이게 한다.
      _sheetFraction = _sheetStartFraction;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_resultsScroll.hasClients) _resultsScroll.jumpTo(0);
      _revealExpandedTile();
    });
  }

  bool _matchesQuery(CourseCatalogItem item) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return item.courseName.toLowerCase().contains(q) ||
        item.courseCode.toLowerCase().contains(q) ||
        item.professor.toLowerCase().contains(q);
  }

  List<CourseCatalogItem> get _filteredResults {
    return _catalog.where((item) {
      if (!_matchesQuery(item)) return false;
      if (!_filters.matches(item)) return false;
      final slot = _pendingSlot;
      if (slot != null &&
          !CourseFilters.matchesSlot(
            item: item,
            day: slot.day,
            startMinutes: slot.startMinutes,
            endMinutes: slot.endMinutes,
          )) {
        return false;
      }
      return true;
    }).toList();
  }

  double get _totalCredits =>
      _confirmedCourses.fold(0.0, (sum, c) => sum + c.credit);

  @override
  Widget build(BuildContext context) {
    // 시간표 만들기 중에 휴대폰의 뒤로가기를 누르면 화면을 통째로 나가 담은
    // 과목이 말없이 사라졌다. 위쪽 뒤로 버튼과 똑같이 처리한다.
    return PopScope(
      canPop: !_editMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onEditBack();
      },
      child: _buildScreen(context),
    );
  }

  Widget _buildScreen(BuildContext context) {
    final now = _now();
    // 거의 흰 바탕이라 상태 표시줄 글자를 어둡게 둔다(앱 테마는 아직 어두운 테마).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: UiColors.page,
        extendBody: true,
        bottomNavigationBar: _addPanelShown
            ? null
            : HomeBottomNav(selectedIndex: HomeTab.timetable, onTap: _onTabTap),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (_editMode)
                TimetableEditBar(
                  creditsLabel: '$_creditsText학점',
                  onBack: _onEditBack,
                  onSave: _openSaveDialog,
                )
              else if (_useFigmaTopBar)
                TimetableTopBar(
                  semesterLabel: '$_year년 $_semester학기',
                  semesterKey: _headerKey,
                  onSemesterTap: _openSemesterMenu,
                  // 햄버거는 예전처럼 저장한 시간표 목록을 바로 연다(사용자 요청,
                  // 2026-11-16). 불러오기·자동 생성·저장은 "시간표 만들기" 화면에 있다.
                  onMoreTap: _useMoreMenu ? _openMoreMenu : _openSavedList,
                  // 시안: 시간표가 비어 있으면 연필 대신 "시간표 만들기" 버튼.
                  // 과목 추가 창이 열려 있으면 닫을 수 있게 연필을 둔다.
                  onEditTap: _confirmedCourses.isEmpty && !_addPanelOpen
                      ? null
                      : () => _setAddPanelOpen(!_addPanelOpen),
                  todayOnly: _todayOnly,
                  onTodayOnlyChanged: _showsNow && _confirmedCourses.isNotEmpty
                      ? (value) => setState(() => _todayOnly = value)
                      : null,
                  message: _todayMessage(now),
                  reminderOn: _isViewingCurrentSemester
                      ? _remindersActive
                      : null,
                  onReminderTap: _openReminderSheet,
                )
              else
                TimetableHeader(
                  semesterLabel: '$_year년 $_semester학기',
                  totalCredits: _totalCredits,
                  savedCount: _savedCount,
                  headerKey: _headerKey,
                  onBack: () => Navigator.of(context).pop(),
                  onSemesterTap: _openSemesterMenu,
                  onSave: _openSaveDialog,
                  readOnlyNote: _readOnlyNote,
                  onOpenSavedList: _openSavedList,
                  onAutoFill: _openAiRecommendWizard,
                  onAddCourse: () => _setAddPanelOpen(!_addPanelOpen),
                ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _bodyHeight = constraints.maxHeight;
                    // 그리드 자체가 아니라 "그리드를 제외한 나머지 요소들의
                    // 실측 높이"를 기준으로 상한을 계산해서, 핸들을 아무리
                    // 당겨도 화면(Column)이 넘치지 않는 값으로만 움직이게
                    // 한다.
                    // 시안(2272-18343): 시트는 화면 높이의 최소 30%~최대 61% 사이를
                    // 손잡이로 끌어 오간다. 격자 높이는 최소 높이만 비워 두고,
                    // 시트를 더 올리면 격자 위로 겹쳐 덮는다(시안 "최대").
                    final screenHeight = MediaQuery.sizeOf(context).height;
                    // 90%는 상단 바 아래 영역보다 클 수 있어, 손잡이가 잘리지
                    // 않게 그 영역 높이를 넘지 않게 한다.
                    double panelHeight(double sheetFraction) => _useFigmaTopBar
                        ? math.min(
                            screenHeight * sheetFraction,
                            constraints.maxHeight,
                          )
                        : constraints.maxHeight * 0.75;
                    final reserveHeight = _useFigmaTopBar
                        ? screenHeight * _sheetMinFraction
                        : panelHeight(_sheetFraction);
                    // 하단 탭 바(extendBody라 아래 여백에 들어 있다)와 그 위 틈.
                    final navReserve =
                        MediaQuery.paddingOf(context).bottom + 10;
                    final displayedGridHeight = _computedMaxGridViewportHeight(
                      filterPanelOpen: false,
                      extraReserve: _addPanelOpen ? reserveHeight : navReserve,
                      minHeight: _addPanelOpen ? null : 120,
                    );
                    _scheduleChromeMeasurement(displayedGridHeight);

                    final gridColumn = Column(
                      children: [
                        Column(
                          key: _chromeAboveGridKey,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_editMode)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  12,
                                  18,
                                  0,
                                ),
                                child: TimetableEditActions(
                                  // 시안처럼 "자동 생성" 옆에 늘 둔다(사용자 요청,
                                  // 2026-11-16: 개설과목이 아직 없는 학기라고 빼지 않음).
                                  showLoadMine: true,
                                  loading: _myTimetableLoading,
                                  onLoadMine: () =>
                                      _loadMyTimetable(announce: true),
                                  onAutoFill: _openAiRecommendWizard,
                                ),
                              )
                            else if (!_useFigmaTopBar)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  24,
                                  4,
                                  20,
                                  0,
                                ),
                                child: QuickActionsRow(
                                  loading: _myTimetableLoading,
                                  onLoadMyTimetable: () =>
                                      _loadMyTimetable(announce: true),
                                  showLoadButton: !_catalogNotReady,
                                  showNotificationToggle:
                                      _isViewingCurrentSemester,
                                  notificationsEnabled: _notificationsEnabled,
                                  onNotificationsChanged:
                                      _onNotificationsToggled,
                                ),
                              ),
                            // 시간표가 비어 있으면 가운데 안내가 대신 알린다.
                            if (_gridNotice(now) == null)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                ),
                                child: MyTimetableStatusBar(
                                  status: _myTimetableStatus,
                                  onRetry: _loadMyTimetable,
                                  semesterWord: _semesterWord,
                                ),
                              ),
                            const SizedBox(height: 8),
                          ],
                        ),
                        if (_useFigmaTopBar && !_editMode)
                          // 격자와 학점 줄을 하단 탭 바 위에서 끝낸다.
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              margin: EdgeInsets.fromLTRB(8, 0, 8, navReserve),
                              // 편집 화면에서 돌아온 첫 프레임엔 높이 실측이 한 박자
                              // 늦어 내용이 잠깐 넘칠 수 있어, 넘침 경고 대신 잘라 보인다.
                              child: SingleChildScrollView(
                                physics: const NeverScrollableScrollPhysics(),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Padding(
                                      key: _gridWrapperKey,
                                      padding: const EdgeInsets.fromLTRB(
                                        6,
                                        6,
                                        6,
                                        0,
                                      ),
                                      child: _gridOrNotice(
                                        now,
                                        displayedGridHeight,
                                      ),
                                    ),
                                    Column(
                                      key: _chromeBelowGridKey,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (!_addPanelOpen) _bottomBar(),
                                        const SizedBox(height: 2),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else ...[
                          // 편집 화면의 그리드.
                          Padding(
                            key: _gridWrapperKey,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(
                                10,
                                12,
                                10,
                                10,
                              ),
                              color: UiColors.page,
                              child: _gridOrNotice(now, displayedGridHeight),
                            ),
                          ),
                          // 하단 탭 바(extendBody)에 그리드가 가려지지 않도록 남기는
                          // 여백. 그리드 최대 높이 계산을 위해 실측 키를 붙인다.
                          SizedBox(
                            key: _chromeBelowGridKey,
                            height: _addPanelOpen ? 0 : 100,
                          ),
                        ],
                      ],
                    );

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        gridColumn,
                        if (_addPanelShown)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: ValueListenableBuilder<double>(
                              valueListenable: _sheetFractionNotifier,
                              builder: (context, sheetFraction, panel) =>
                                  SizedBox(
                                    height: panelHeight(sheetFraction),
                                    child: panel,
                                  ),
                              child: IgnorePointer(
                                ignoring: !_addPanelOpen,
                                child: SlideTransition(
                                  position: _addPanelOffset,
                                  child: _buildAddPanel(),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 검색 필터 칸의 선택지(학년·이수구분·학점·영역). 개설과목 전체를 훑어야 해서
  /// 목록이 바뀔 때만 다시 만든다. [_catalog]는 늘 새 리스트로 바꿔 끼우므로
  /// 같은 객체면 내용도 같다.
  ({
    List<String> grades,
    List<String> courseTypes,
    List<double> credits,
    List<String> areas,
  })?
  _filterOptions;
  List<CourseCatalogItem>? _filterOptionsSource;
  Map<String, String>? _filterOptionsAreas;

  Widget _buildAddPanel() {
    if (!identical(_filterOptionsSource, _catalog) ||
        !identical(_filterOptionsAreas, _filters.areaByCourse)) {
      _filterOptionsSource = _catalog;
      _filterOptionsAreas = _filters.areaByCourse;
      _filterOptions = (
        grades: _catalog.map((e) => e.targetGrade).toSet().toList()..sort(),
        courseTypes: _catalog.map((e) => e.courseType).toSet().toList()..sort(),
        // 3.0 넘는 학점(복수전공/논문 등 예외적인 값)은 필터 옵션에서 숨긴다 —
        // 사용자 요청.
        credits:
            _catalog
                .map((e) => e.credit)
                .where((c) => c <= 3.0)
                .toSet()
                .toList()
              ..sort(),
        // 영역 이름표 순서(1~9, A~C)대로, 이번 학기 개설과목에 있는 영역만.
        areas: [
          for (final area in kElectiveAreaNames.keys)
            if (_catalog.any((e) => _areaOf(e) == area)) area,
        ],
      );
    }
    final (:grades, :courseTypes, :credits, :areas) = _filterOptions!;
    // 전공 메뉴: 내 학과를 맨 위에, 나머지는 가나다순.
    final myDept = _myDepartment;
    final departments = [
      ?myDept,
      ...(kDepartmentCodes.keys.where((d) => d != myDept).toList()..sort()),
    ];

    return CourseAddPanel(
      onClose: () => _setAddPanelOpen(false),
      // 새 화면에서는 손잡이로 시트 높이를 최소~최대 사이로 바꾼다(닫기는 뒤로가기).
      onHandleDragUpdate: _useFigmaTopBar ? _onSheetDragUpdate : null,
      onHandleDragEnd: _useFigmaTopBar ? _onSheetDragEnd : null,
      searchFilterBar: SearchFilterBar(
        controller: _searchController,
        focusNode: _searchFocusNode,
        onQueryChanged: (q) => setState(() => _query = q),
        filters: _filters,
        filterPanelOpen: _filterPanelOpen,
        // 필터를 열어도 시트 높이는 그대로 둔다(예전엔 최대로 올렸는데 시트가
        // 갑자기 튀어 올라 사용자 지적, 2026-11-16). 필터 칸은 시트 안에서 민다.
        // 필터를 접으면 필터링을 끈 것으로 보고 고른 값을 모두 푼다. 접은 뒤에
        // "2학년" 같은 칩이 남아 목록을 몰래 거르지 않게(사용자 지적, 2026-11-16).
        onToggleFilterPanel: () => setState(() {
          _filterPanelOpen = !_filterPanelOpen;
          if (!_filterPanelOpen) _filters.clear();
        }),
        onFiltersChanged: () => setState(() {}),
        availableGrades: grades,
        availableCourseTypes: courseTypes,
        availableCredits: credits,
        availableAreas: areas,
        availableDepartments: departments,
        onDepartmentSelected: _selectDepartment,
        pendingSlot: _pendingSlot,
        onClearPendingSlot: _clearPendingSlot,
      ),
      results: _buildResultsList(),
    );
  }

  /// 과목의 교양 영역(예: "1"). 모르면 null.
  String? _areaOf(CourseCatalogItem item) =>
      _filters.areaByCourse['${item.courseCode}-${item.section}'];

  /// 검색어와 필터, 고른 빈 시간을 모두 지워 전체 과목을 다시 보여 준다.
  void _resetSearch() {
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() {
      _query = '';
      _filters.clear();
      _pendingSlot = null;
    });
  }

  /// 과목 목록 대신 보여 줄 것(불러오는 중·실패·결과 없음). 목록을 보여 줄 수
  /// 있으면 null.
  Widget? _buildResultsStatus() {
    if (!_hasSession) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            '로그인 정보가 없어 과목을 검색할 수 없어요.\n다시 로그인해 주세요.',
            textAlign: TextAlign.center,
            style: TextStyle(color: TimetableColors.textSecondary),
          ),
        ),
      );
    }

    if (_catalogLoading) {
      return const Center(
        child: CircularProgressIndicator(color: TimetableColors.accent),
      );
    }

    if (_catalogError != null) {
      // 작은 폰에서 글자를 키우면 자리가 모자라 스크롤되게 한다.
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _catalogError!,
                style: const TextStyle(color: TimetableColors.textSecondary),
              ),
              const SizedBox(height: 8),
              Pressable.effect(
                child: TextButton(
                  onPressed: () => _loadCatalog(forceRefresh: true),
                  child: const Text('다시 시도'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 전공을 골랐는데 그 학과 과목을 아직 받는 중이다.
    if (_filters.department != null && _filters.departmentCourses == null) {
      return const Center(
        child: CircularProgressIndicator(color: TimetableColors.accent),
      );
    }

    if (_filteredResults.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '조건에 맞는 과목이 없어요',
                style: TextStyle(
                  color: UiColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Pressable(
                key: const ValueKey('timetable-search-reset'),
                onTap: _resetSearch,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: quietBox(radius: 13),
                  child: const Text(
                    '전체 과목 보기',
                    style: TextStyle(
                      color: UiColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return null;
  }

  Widget _buildResultsList() {
    final status = _buildResultsStatus();
    final pinned = _useFigmaTopBar ? _pinnedCourse : null;
    if (status != null && pinned == null) return status;

    if (_useFigmaTopBar) {
      // 격자에서 고른 과목은 (목록 아래쪽에 있어도) 맨 위로 올려 펼쳐 둔다.
      // 개설과목을 못 받았거나 아직 안 나온 학기여도 고른 과목은 보여 준다.
      final pinnedKey = pinned == null ? null : _courseKey(pinned);
      final items = [
        ?pinned,
        if (status == null)
          ..._filteredResults.where((r) => _courseKey(r) != pinnedKey),
      ];
      return ListView.builder(
        controller: _resultsScroll,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
        itemCount: items.length + (status == null ? 0 : 1),
        itemBuilder: (context, index) {
          if (index == items.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: status,
            );
          }
          final item = items[index];
          final key = _courseKey(item);
          final expanded = _expandedCourseKey == key;
          final added = _isAdded(item);
          return CourseResultTile(
            key: expanded ? _expandedTileKey : ValueKey('course-tile-$key'),
            course: item,
            expanded: expanded,
            alreadyAdded: added,
            highlighted: pinnedKey == key,
            hasConflict: !added && _conflictsWith(item).isNotEmpty,
            area: _areaOf(item),
            onTap: () => _onResultTileTap(item),
            onAdd: () => _addCourseResolvingConflicts(item),
            onViewSyllabus: () => _openSyllabus(item),
            onShowOnMap: (building) => _openBuildingOnMap(building, item.room),
          );
        },
      );
    }

    final results = _filteredResults;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
      itemCount: results.length,
      itemBuilder: (context, index) {
        final item = results[index];
        return CourseResultCard(
          course: item,
          onAdd: () => _addCourse(item),
          onViewDetail: () => _showCourseDetail(item),
        );
      },
    );
  }

  /// 하단 탭 바를 눌렀을 때. 0(시간표)은 이미 이 화면이라 아무것도 하지 않는다.
  /// 다른 탭은 홈이 넘겨준 [TimetableScreen.onTabTap]으로 그 탭 화면으로 바꾼다
  /// (세션/콜백을 가진 쪽이 홈이라서). 콜백이 없으면 이전 화면으로 돌아간다.
  void _onTabTap(int index) {
    if (index == 0) return;
    final onTabTap = widget.onTabTap;
    if (onTabTap != null) {
      onTabTap(index);
    } else {
      Navigator.of(context).pop();
    }
  }
}
