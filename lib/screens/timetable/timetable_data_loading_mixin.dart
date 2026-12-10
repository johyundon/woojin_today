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
    setState(() {
      _catalogLoading = true;
      _catalogLoaded = false;
      _catalogError = null;
    });
    try {
      final catalog = await SessionCache.getCourseCatalog(
        _courseCatalogService,
        year: _year,
        semester: _semester,
        jsessionId: widget.jsessionId!,
        wmonid: widget.wmonid!,
        icKwa: '%',
        userId: widget.userId2,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _catalogLoading = false;
        _catalogLoaded = true;
      });
    } on CourseCatalogException catch (e) {
      if (!mounted) return;
      setState(() {
        _catalogLoading = false;
        _catalogError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _catalogLoading = false;
        _catalogError = '개설과목을 불러오지 못했어요.';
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

  /// 내 시간표 응답에 과목 정보가 다 들어 있어 개설과목 조회 없이 그리드를
  /// 채운다. 결과는 [_myTimetableStatus]로 화면 아래 안내(빈 상태/실패+다시
  /// 시도)에 쓰인다.
  /// [announce]면(사용자가 "내 시간표 불러오기"를 누른 경우) 불러온 뒤 위쪽 배너로
  /// 알린다. 이미 불러온 시간표를 다시 채우면 화면이 그대로라 눌러도 안 되는
  /// 것처럼 보여서다. 화면을 열 때의 자동 불러오기에서는 띄우지 않는다.
  Future<void> _loadMyTimetable({bool announce = false}) async {
    if (!_hasFullSession) return;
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
      if (!mounted) return;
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
      if (!mounted) return;
      setState(() {
        _myTimetableLoading = false;
        _myTimetableStatus = MyTimetableStatus.failed;
      });
    }
  }
}
