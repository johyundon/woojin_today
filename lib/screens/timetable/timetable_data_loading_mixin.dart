part of 'timetable_screen.dart';

/// 개설과목 조회, 내 시간표 조회, 저장된 시간표 개수 로딩을 담당하는 믹스인.
mixin TimetableDataLoadingMixin on TimetableSessionMixin {
  Future<void> _loadSavedCount() async {
    final items = await _savedTimetableStorage.loadAll();
    if (!mounted) return;
    setState(() => _savedCount = items.length);
  }

  Future<void> _loadCatalog({bool forceRefresh = false}) async {
    if (!_hasSession) return;
    final year = _year;
    final semester = _semester;
    // 받는 사이 학기를 바꿨으면 늦게 온 결과(실패 포함)를 버린다.
    bool stale() => !mounted || _year != year || _semester != semester;
    setState(() {
      _catalogLoading = true;
      _catalogLoaded = false;
      _catalogError = null;
    });
    try {
      final catalog = await SessionCache.getCourseCatalog(
        _courseCatalogService,
        year: year,
        semester: semester,
        jsessionId: widget.jsessionId!,
        wmonid: widget.wmonid!,
        icKwa: '%',
        userId: widget.userId2,
        forceRefresh: forceRefresh,
      );
      if (stale()) return;
      setState(() {
        _catalog = catalog;
        _catalogLoading = false;
        _catalogLoaded = true;
      });
    } on CourseCatalogException catch (e) {
      if (stale()) return;
      setState(() {
        _catalogLoading = false;
        _catalogError = e.message;
      });
    } catch (e) {
      if (stale()) return;
      setState(() {
        _catalogLoading = false;
        _catalogError = '학교 과목 목록을 불러오지 못했어요.';
      });
    }
  }

  /// 교선 과목마다 몇 영역인지 받아 필터와 과목 칸에 쓴다. 개설과목 자료엔
  /// 영역이 없어서(이수구분이 그냥 "교선") 강의계획서 영역 목록 12개로
  /// 만든다. "시간표 만들기" 시트를 열 때 한 학기에 한 번만 부르고, 받은
  /// 목록은 기기에 90일 저장돼 다음부터는 학교에 묻지 않는다(사용자 결정,
  /// 2026-12-10). 하나도 못 받았으면 다음에 시트를 열 때 다시 해 본다.
  Future<void> _loadElectiveAreas() async {
    if (!_hasFullSession) return;
    final key = '$_year:$_semester';
    if (_electiveAreasFor == key) return;
    _electiveAreasFor = key;
    final service = widget.syllabusService ?? ServiceFactory.syllabus();
    final areas = await service.fetchElectiveAreas(
      year: _year,
      semester: _semester,
      jsessionId: widget.jsessionId!,
      wmonid: widget.wmonid!,
      userId2: widget.userId2!,
    );
    // 받는 사이 학기를 바꿨으면 버린다.
    if (!mounted || _electiveAreasFor != key) return;
    if (areas.isEmpty) _electiveAreasFor = null;
    setState(() => _filters.areaByCourse = areas);
  }

  /// 전공 메뉴 맨 위에 둘 내 학과를 읽는다. 학생 정보는 홈에서 이미 불러와
  /// 저장돼 있어 보통 새 요청이 없다. 못 읽으면 그냥 둔다.
  Future<void> _loadMyDepartment() async {
    final userId2 = widget.userId2;
    if (!_hasFullSession || userId2 == null || _myDepartment != null) return;
    try {
      final info = await SessionCache.getStudentInfo(
        widget.studentInfoService ?? ServiceFactory.studentInfo(),
        userId2: userId2,
      );
      final name = matchDepartmentName(info.department);
      if (!mounted || name == null) return;
      setState(() => _myDepartment = name);
    } catch (e) {
      debugPrint('[Timetable] 내 학과 읽기 실패: $e');
    }
  }

  /// 전공 메뉴에서 학과를 골랐다(null = 전체). 전체 개설과목엔 과목마다 학과가
  /// 없어서 그 학과 과목을 학교에 따로 묻는다. 학과·학기마다 한 번만 묻고
  /// 기기에 저장한다. 받는 동안 목록엔 불러오는 표시가 나온다.
  Future<void> _selectDepartment(String? name) async {
    setState(() {
      _filters.department = name;
      _filters.departmentCourses = null;
    });
    final code = name == null ? null : kDepartmentCodes[name];
    if (code == null || !_hasFullSession) {
      if (name != null) setState(() => _filters.department = null);
      return;
    }
    final term = '$_year:$_semester';
    try {
      final items = await SessionCache.getCourseCatalog(
        _courseCatalogService,
        year: _year,
        semester: _semester,
        jsessionId: widget.jsessionId!,
        wmonid: widget.wmonid!,
        icKwa: 'B41005',
        icKwa1: code,
        userId: widget.userId2,
      );
      // 받는 사이 다른 학과를 골랐거나 학기를 바꿨으면 버린다.
      if (!mounted ||
          _filters.department != name ||
          '$_year:$_semester' != term) {
        return;
      }
      setState(
        () => _filters.departmentCourses = {
          for (final i in items) '${i.courseCode}-${i.section}',
        },
      );
    } catch (e) {
      debugPrint('[Timetable] 학과 과목 조회 실패: $e');
      if (!mounted || _filters.department != name) return;
      setState(() => _filters.department = null);
      showTopBanner(
        context,
        title: '$name 과목을 불러오지 못했어요',
        message: '잠시 뒤 다시 골라 주세요.',
        icon: Icons.error_outline_rounded,
      );
    }
  }

  /// 내 시간표 요청 번호. 늦게 온 응답이 지금 화면을 덮어쓰지 않게, 마지막
  /// 요청의 결과만 쓴다.
  int _myTimetableRequest = 0;

  /// 받고 있던 내 시간표를 버린다. 학기를 바꾸거나 저장한 시간표를 열 때
  /// setState 안에서 부른다.
  void _discardMyTimetableLoad() {
    _myTimetableRequest++;
    _myTimetableLoading = false;
    _myTimetableStatus = MyTimetableStatus.idle;
  }

  /// 화면을 열거나 학기를 바꿨을 때 처음 보일 시간표. 저장한 시간표 중 "먼저
  /// 보기"로 정해 둔 것이 이 학기 것이면 그것을, 아니면 학교의 내 시간표를
  /// 보여 준다.
  Future<void> _loadInitialTimetable() async {
    final request = ++_myTimetableRequest;
    if (_hasFullSession) setState(() => _myTimetableLoading = true);
    SavedTimetable? preferred;
    try {
      preferred = await _savedTimetableStorage.loadPreferred(
        year: _year,
        semester: _semester,
      );
    } catch (e) {
      debugPrint('[Timetable] 먼저 볼 시간표 읽기 실패: $e');
    }
    if (!mounted || request != _myTimetableRequest) return;
    if (preferred == null) return _loadMyTimetable();
    final courses = preferred.courses;
    setState(() {
      _confirmedCourses = courses;
      _myTimetableLoading = false;
      _myTimetableStatus = MyTimetableStatus.idle;
    });
  }

  /// 내 시간표 응답에 과목 정보가 다 들어 있어 개설과목 조회 없이 그리드를
  /// 채운다. 결과는 [_myTimetableStatus]로 화면 아래 안내(빈 상태/실패+다시
  /// 시도)에 쓰인다.
  /// [announce]면(사용자가 "내 시간표 불러오기"를 누른 경우) 불러온 뒤 위쪽 배너로
  /// 알린다. 이미 불러온 시간표를 다시 채우면 화면이 그대로라 눌러도 안 되는
  /// 것처럼 보여서다. 화면을 열 때의 자동 불러오기에서는 띄우지 않는다.
  Future<void> _loadMyTimetable({bool announce = false}) async {
    if (!_hasFullSession) return;
    final request = ++_myTimetableRequest;
    setState(() {
      _myTimetableLoading = true;
      _myTimetableStatus = MyTimetableStatus.idle;
    });
    try {
      final myTimetable = await SessionCache.getMyTimetable(
        _myTimetableService,
        year: _year,
        semester: _semester,
        jsessionId: widget.jsessionId!,
        wmonid: widget.wmonid!,
        userId2: widget.userId2!,
      );
      if (!mounted || request != _myTimetableRequest) return;
      if (_isViewingCurrentSemester) SessionCache.lastMyTimetable = myTimetable;
      setState(() {
        _confirmedCourses = myTimetable.courses
            .map(PlannedCourse.fromCatalogItem)
            .toList();
        _myTimetableLoading = false;
        _myTimetableStatus = myTimetable.courses.isEmpty
            ? MyTimetableStatus.empty
            : MyTimetableStatus.idle;
      });
      if (announce && myTimetable.courses.isNotEmpty) {
        showTopBanner(
          context,
          title: '내 시간표를 불러왔어요',
          message: '$_year년 $_semester학기 ${myTimetable.courses.length}과목',
          icon: Icons.event_available_rounded,
        );
      }
    } catch (e) {
      debugPrint('[Timetable] 내 시간표 조회 실패: $e');
      if (!mounted || request != _myTimetableRequest) return;
      setState(() {
        _myTimetableLoading = false;
        _myTimetableStatus = MyTimetableStatus.failed;
      });
    }
  }
}
