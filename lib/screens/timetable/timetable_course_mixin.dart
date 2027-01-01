part of 'timetable_screen.dart';

/// 빈 셀 탭, 과목 추가, AI 시간표 자동 생성 진입 등 확정 과목
/// 목록(_confirmedCourses)을 직접 조작하는 책임.
mixin TimetableCourseMixin on TimetableSessionMixin {
  void _onEmptyCellTap(Weekday day, int startHour) {
    setState(() => _pendingSlot = PendingSlot(day: day, startHour: startHour));
  }

  void _clearPendingSlot() {
    setState(() => _pendingSlot = null);
  }

  void _addCourse(CourseCatalogItem item) {
    if (_takenRecordOf(item) != null) return;
    final planned = PlannedCourse.fromCatalogItem(item);
    setState(() {
      // 분반(시간대)만 다르고 과목코드가 같으면 같은 과목이다 — 새로 고른
      // 분반으로 교체한다(동시에 여러 분반을 담지 못하게).
      _confirmedCourses = [
        ..._confirmedCourses.where((c) => c.courseCode != planned.courseCode),
        planned,
      ];
      _pendingSlot = null;
    });
  }

  /// "시간표 만들기" 화면에서 블록의 "×"를 눌렀을 때 그 과목을 뺀다.
  void _removeCourse(PlannedCourse course) {
    setState(() {
      _confirmedCourses = _confirmedCourses
          .where((c) => c.key != course.key)
          .toList();
    });
  }

  /// 그리드 위 반짝이(AI) 버튼 — 5단계 설문([AiRecommendWizardScreen])으로
  /// 이동한다. 실제 추천 생성은 [_onAiRecommendSubmit]에서 처리한다.
  void _openAiRecommendWizard() {
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.autoTimetable),
        builder: (_) => AiRecommendWizardScreen(
          onSubmit: _onAiRecommendSubmit,
          loadMyGrade: _loadMyGrade,
        ),
      ),
    );
  }

  /// 설문 5단계 "시간표 만들기"를 눌렀을 때 호출된다. 답변으로 후보
  /// 시간표를 만들어 결과 화면([AiRecommendResultScreen])으로 넘어간다.
  Future<void> _onAiRecommendSubmit(
    BuildContext stepContext,
    AiRecommendAnswers answers,
  ) async {
    // 추천할 개설과목이 없으면 이유에 맞는 알림창을 띄우고 멈춘다.
    if (_catalogLoading) {
      await showTimetableNoticeDialog(
        stepContext,
        icon: Icons.hourglass_top_rounded,
        title: '학교 과목 목록을 불러오는 중이에요',
        message: '잠시 후 다시\n시간표 만들기를 눌러 주세요.',
      );
      return;
    }
    if (_catalogError != null) {
      await showTimetableNoticeDialog(
        stepContext,
        icon: Icons.error_outline_rounded,
        title: '학교 과목 목록을 불러오지 못했어요',
        message: '인터넷 연결을 확인한 뒤\n다시 시도해 주세요.',
      );
      return;
    }
    if (_catalog.isEmpty) {
      await showCatalogNotReadyDialog(
        stepContext,
        year: _year,
        semester: _semester,
      );
      return;
    }

    final profile = await _loadAiRecommendProfile(answers);
    // 들은 과목을 빼려면 졸업 학점 자료가 있어야 한다. 늦으면 빼지 않고 만든다.
    await _creditLoad?.timeout(const Duration(seconds: 5), onTimeout: () {});
    if (!stepContext.mounted) return;
    // 지금 시간표와 상관없이 새로 짜므로, 담긴 과목도 들은 적이 있으면 뺀다.
    final catalog = _takenCourses.without(
      _catalog,
      year: _year,
      semester: _semester,
    );

    await Navigator.of(stepContext).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.autoTimetableResult),
        builder: (_) => AiRecommendResultScreen(
          candidates: generateTimetableCandidates(
            catalog: catalog,
            answers: answers,
            profile: profile,
          ),
          answers: answers,
          onRegenerate: () async => generateTimetableCandidates(
            catalog: catalog,
            answers: answers,
            profile: profile,
          ),
          onConfirm: (chosen) {
            setState(() => _confirmedCourses = chosen);
            // 결과 화면 + 설문 화면을 모두 닫고 시간표 화면으로 돌아간다.
            Navigator.of(context).pop();
            Navigator.of(context).pop();
            showTopBanner(
              context,
              title: '우진이',
              message: '${chosen.length}과목으로 시간표를 채웠어요.',
            );
          },
        ),
      ),
    );
  }

  /// 내 학년(1~4). 학생 정보는 홈에서 이미 불러와 저장돼 있어 보통 새 요청이
  /// 없다. 세션이 없거나 못 읽으면 null.
  Future<int?> _loadMyGrade() async {
    final userId2 = widget.userId2;
    if (!_hasFullSession || userId2 == null) return null;
    final info = await SessionCache.getStudentInfo(
      widget.studentInfoService ?? ServiceFactory.studentInfo(),
      userId2: userId2,
    );
    return int.tryParse(
      RegExp(r'[1-4]').firstMatch(info.grade ?? '')?.group(0) ?? '',
    );
  }

  /// 자동 생성이 참고할 내 학과 전공 목록, 타전공(복수전공) 학과 전공 목록,
  /// 학년. 학생 정보는 홈에서 이미 불러와 저장돼 있어 보통 새 요청이 없고,
  /// 학과별 개설과목은 학과·학기마다 한 번만 학교에 묻고 기기에 저장한다.
  /// 못 구하면 그 부분은 가리지 않는다.
  Future<AiRecommendProfile> _loadAiRecommendProfile(
    AiRecommendAnswers answers,
  ) async {
    final userId2 = widget.userId2;
    if (!_hasFullSession || userId2 == null) {
      return const AiRecommendProfile();
    }
    try {
      final info = await SessionCache.getStudentInfo(
        widget.studentInfoService ?? ServiceFactory.studentInfo(),
        userId2: userId2,
      );
      final grade = int.tryParse(
        RegExp(r'[1-4]').firstMatch(info.grade ?? '')?.group(0) ?? '',
      );
      final deptName = matchDepartmentName(info.department);
      final majors = await _departmentMajorCodes(deptName, userId2);
      final second = answers.secondMajorDepartment;
      final secondMajors = second == null || second == deptName
          ? null
          : await _departmentMajorCodes(second, userId2);
      return AiRecommendProfile(
        myMajorCourseCodes: majors,
        secondMajorCourseCodes: secondMajors,
        myGrade: grade,
      );
    } catch (e) {
      debugPrint('[AiRecommend] 내 학과·학년 읽기 실패: $e');
      return const AiRecommendProfile();
    }
  }

  /// [departmentName] 학과의 이번 학기 전공 과목코드. 학과 코드를 모르거나
  /// 목록이 비면 null.
  Future<Set<String>?> _departmentMajorCodes(
    String? departmentName,
    String userId2,
  ) async {
    final code = departmentName == null
        ? null
        : kDepartmentCodes[departmentName];
    if (code == null) return null;
    final dept = await SessionCache.getCourseCatalog(
      _courseCatalogService,
      year: _year,
      semester: _semester,
      jsessionId: widget.jsessionId!,
      wmonid: widget.wmonid!,
      icKwa: 'B41005',
      icKwa1: code,
      userId: userId2,
    );
    return dept.isEmpty ? null : {for (final i in dept) i.courseCode};
  }
}
