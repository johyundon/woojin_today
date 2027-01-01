part of 'timetable_screen.dart';

/// [TimetableScreen]의 화면 전역 상태.
///
/// 데이터 로딩/학기 이동/과목 관리/저장·불러오기 등 다른 모든 책임
/// 믹스인이 공유해서 읽고 쓰는 핵심 필드(주입된 서비스, 학기, 확정/개설
/// 과목 목록, 검색·필터 상태)만 모아둔다 — 책임별로 쪼개려 해도 이
/// 필드들은 거의 모든 책임이 동시에 건드려서 한쪽에만 두면 순환 의존이
/// 생기므로, 공용 베이스 믹스인으로 분리했다. 실제 동작(메서드)은 각
/// 책임별 믹스인(TimetableDataLoadingMixin 등)에 둔다.
mixin TimetableSessionMixin on State<TimetableScreen> {
  late final CourseCatalogServiceBase _courseCatalogService;
  late final MyTimetableServiceBase _myTimetableService;
  late final SavedTimetableStorage _savedTimetableStorage;
  late final DateTime Function() _now;

  late int _year;
  late int _semester;
  final _headerKey = GlobalKey();

  List<PlannedCourse> _confirmedCoursesValue = [];

  /// 그리드에 확정된 과목. 새 목록을 넣을 때마다 [_onConfirmedCoursesChanged]가
  /// 불려 강의시간 알림을 다시 맞춘다(과목 추가/삭제·불러오기 등 모든 경로 공통).
  List<PlannedCourse> get _confirmedCourses => _confirmedCoursesValue;
  set _confirmedCourses(List<PlannedCourse> courses) {
    _confirmedCoursesValue = courses;
    _onConfirmedCoursesChanged();
  }

  /// "시간표 만들기" 화면을 열 때의 과목 목록. 뒤로가기 때 이것과 달라졌으면
  /// "작성 중인 내용이 있어요" 확인창을 띄우고, 나가면 이 목록으로 되돌린다.
  /// 저장하면 지금 목록으로 바꾼다.
  List<PlannedCourse> _editStartCourses = const [];

  /// 이미 들은 과목. 졸업 학점 자료를 못 받으면 비어 있고, 아무것도 막지 않는다.
  TakenCourses _takenCourses = TakenCourses.none;

  /// 졸업 학점 자료를 받는 중인 요청. 자동 생성이 이 값을 잠깐 기다린다.
  Future<void>? _creditLoad;

  /// 이미 들어서 담을 수 없는 과목이면 그 기록. 지금 시간표나 만들기를 시작할 때
  /// 있던 과목은 본인이 이미 넣은 것이라 막지 않는다.
  GraduationCourseRecord? _takenRecordOf(CourseCatalogItem item) {
    bool isMine(PlannedCourse c) => c.courseCode == item.courseCode;
    if (_confirmedCourses.any(isMine) || _editStartCourses.any(isMine)) {
      return null;
    }
    return _takenCourses.find(item, year: _year, semester: _semester);
  }

  /// [TimetableReminderMixin]이 구현한다.
  void _onConfirmedCoursesChanged();
  List<CourseCatalogItem> _catalog = [];
  bool _catalogLoading = false;
  String? _catalogError;

  /// 지금 학기 학교 과목 목록을 불러오기까지 끝냈는지(성공한 경우만 true).
  bool _catalogLoaded = false;

  /// 개설과목을 불러왔는데 비어 있다 = 학교가 그 학기 시간표를 아직 올리지
  /// 않았다(예: 다음 학기). 이때는 내 시간표도 있을 수 없어 불러오지 않는다.
  bool get _catalogNotReady => _catalogLoaded && _catalog.isEmpty;
  bool _myTimetableLoading = false;
  MyTimetableStatus _myTimetableStatus = MyTimetableStatus.idle;

  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  String _query = '';
  final _filters = CourseFilters();

  /// 교양 영역 목록을 받았거나 받는 중인 학기("연도:학기"). 같은 학기에
  /// 시트를 다시 열 때 또 부르지 않으려고 둔다.
  String? _electiveAreasFor;

  /// 로그인한 학생의 학과(학과 코드표의 이름). 전공 메뉴 맨 위에 둔다.
  /// 시트를 처음 열 때 읽고, 못 읽으면 null이라 가나다순 목록만 보인다.
  String? _myDepartment;
  bool _filterPanelOpen = false;
  bool _addPanelOpen = false;
  PendingSlot? _pendingSlot;

  int _savedCount = 0;

  /// 지금 보고 있는 학기가 이번 학기인지. 강의시간 알림은 이번 학기 과목으로만
  /// 예약한다.
  bool get _isViewingCurrentSemester {
    final current = estimateCurrentSemester(_now());
    return current.year == _year && current.semester == _semester;
  }

  bool get _hasSession => widget.jsessionId != null && widget.wmonid != null;
  bool get _hasFullSession => _hasSession && widget.userId2 != null;
}
