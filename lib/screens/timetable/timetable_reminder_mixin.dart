part of 'timetable_screen.dart';

/// "강의시간 알림" 토글과 실제 로컬 알림 예약을 맡는다.
///
/// 켜져 있는 동안은 그리드의 과목([_confirmedCourses])이 바뀔 때마다 강의시간
/// 알림을 전부 취소하고 지금 과목으로 다시 예약한다(수업 10분 전, 수업이 있는
/// 날마다 한 번씩. 방학과 공휴일은 뺀다).
/// 예약은 OS가 들고 있어서 앱을 꺼도 계속 울린다.
///
/// 이번 학기를 볼 때만 예약을 바꾼다. 지난·다음 학기를 보는 동안에는 이번
/// 학기 알림을 그대로 두고, 화면에서도 알림 스위치를 숨긴다.
mixin TimetableReminderMixin on TimetableSessionMixin {
  late final NotificationService _notificationService =
      widget.notificationService ?? NotificationService.instance;
  late final ClassReminderSettings _reminderSettings =
      widget.classReminderSettings ?? ClassReminderSettings();

  bool _notificationsEnabled = false;

  /// 휴대폰 설정에서 이 앱의 알림을 막아 둔 것을 확인했는지.
  bool _reminderBlocked = false;

  /// 상태가 바뀌면 열려 있는 알림 창도 다시 그린다.
  final _reminderChanged = ValueNotifier<int>(0);

  void _setReminder(VoidCallback change) {
    setState(change);
    _reminderChanged.value++;
  }

  /// "설정 열기"로 나갔는지. 알림을 허용하고 돌아오면 바로 켠다.
  bool _openedSettings = false;

  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: _onReturnToApp,
  );

  void _disposeReminder() {
    _lifecycle.dispose();
    _reminderChanged.dispose();
  }

  /// 알림이 실제로 울리는 상태인지. 휴대폰 설정에서 막혔으면 꺼진 것으로 보여 준다.
  bool get _remindersActive => _notificationsEnabled && !_reminderBlocked;

  /// 오늘이 방학이라 들을 수업이 없는지.
  bool get _resting =>
      SessionCache.breakCourses?.isEmpty ??
      !isRegularClassPeriod(_reminderSchedule, _now());

  /// 새 학기 과목은 2월이나 8월에 앱을 열어야 예약된다.
  String get _openAppText {
    final month = _now().month;
    return '${month >= 3 && month <= 8 ? 8 : 2}월에 앱을 한 번 열어 주세요.';
  }

  /// 알림 창에 적는 설명: 막혔으면 이유를, 켜졌으면 다음에 언제 울리는지.
  String get _reminderDetail {
    if (_reminderBlocked) return '폰 설정에서 이 앱의 알림이 막혀 있어요.';
    if (!_notificationsEnabled) return '지금은 꺼져 있어요.';
    final plan = _reminderPlan;
    if (plan.isNotEmpty) return '다음 알림은 ${_reminderTime(plan.first.at)}에 울려요.';
    return _confirmedCourses.isEmpty
        ? '시간표에 과목을 넣으면 그때부터 울려요.'
        : '남은 수업이 없어요. $_openAppText';
  }

  /// 방학 팝업의 둘째 줄. 글을 줄여 달라는 요청(2027-01-01)이 있어 한 마디만 쓴다.
  String get _restingDetail {
    if (!_notificationsEnabled) return '개강하면 알림을 켤 수 있어요.';
    if (_reminderBlocked) return '폰 설정에서 이 앱의 알림을 켜 주세요.';
    final plan = _reminderPlan;
    return plan.isEmpty
        ? _openAppText
        : '${_reminderTime(plan.first.at)}부터 울려요.';
  }

  /// 알림 시각: "오늘 9시 50분", "수요일 9시 50분", "3월 2일 화요일 9시 50분".
  String _reminderTime(DateTime at) {
    final now = _now();
    final weekday = '${weekdayLabelsMonFirst[at.weekday - 1]}요일';
    final day = DateUtils.isSameDay(at, now)
        ? '오늘'
        // 일주일 넘게 남았으면 요일만으로는 언제인지 알 수 없다.
        : at.difference(now).inDays < 6
        ? weekday
        : '${at.month}월 ${at.day}일 $weekday';
    return '$day ${koreanTime(at.hour * 60 + at.minute)}';
  }

  /// 종 버튼. 방학에는 켜고 끌 수 없고 안내 팝업만 뜬다(사용자 요청,
  /// 2027-01-01). 켜 둔 설정은 그대로 남아 개강하면 다시 울린다.
  void _onReminderTap() => _resting
      ? showTimetableNoticeDialog(
          context,
          title: '방학에는 수업 알림이 안 울려요',
          message: _restingDetail,
        )
      : _openReminderSheet();

  void _openReminderSheet() => showClassReminderSheet(
    context,
    refresh: _reminderChanged,
    state: () => (
      on: _remindersActive,
      blocked: _reminderBlocked,
      detail: _reminderDetail,
    ),
    onChanged: _onNotificationsToggled,
    onOpenSettings: () {
      _openedSettings = true;
      Geolocator.openAppSettings();
    },
  );

  Future<bool> _hasPermission() async {
    try {
      return await _notificationService.hasPermission();
    } catch (e) {
      debugPrint('[ClassReminder] 알림 권한 확인 실패: $e');
      return true;
    }
  }

  Future<void> _onReturnToApp() async {
    final openedSettings = _openedSettings;
    _openedSettings = false;
    if (!openedSettings && !_notificationsEnabled && !_reminderBlocked) return;
    final granted = await _hasPermission();
    if (!mounted) return;
    if (openedSettings && granted) {
      await _turnOnReminders();
    } else if (_reminderBlocked == granted) {
      _setReminder(() => _reminderBlocked = !granted);
    }
  }

  /// 이번 달과 다음 달 학사일정. 홈이 받아 둔 것만 읽고 학교에 묻지 않는다.
  List<AcademicScheduleItem> _reminderSchedule = const [];

  Future<void> _loadReminderSchedule() async {
    final now = _now();
    _reminderSchedule = [
      for (final month in [now.month, now.month + 1])
        ...?await AcademicScheduleService.readSaved(
          DateTime(now.year, month).year,
          DateTime(now.year, month).month,
        ),
    ];
  }

  /// 지금 과목으로 울릴 알림. 방학에는 홈이 받아 둔 계절학기 과목도 함께 본다.
  List<PlannedClassReminder> get _reminderPlan => planClassReminders(
    term: _confirmedCourses,
    seasonal:
        SessionCache.breakCourses
            ?.map(PlannedCourse.fromCatalogItem)
            .toList() ??
        const [],
    schedule: _reminderSchedule,
    now: _now(),
  );

  Future<void> _loadReminderSetting() async {
    _lifecycle; // 앱으로 돌아올 때를 듣기 시작한다.
    await _loadReminderSchedule();
    final enabled = await _reminderSettings.isEnabled();
    if (!mounted || !enabled) return;
    final granted = await _hasPermission();
    if (!mounted) return;
    _setReminder(() {
      _notificationsEnabled = true;
      _reminderBlocked = !granted;
    });
    // 설정을 읽는 사이에 시간표가 먼저 채워졌으면 그 과목으로 맞춘다.
    if (_confirmedCourses.isNotEmpty && _isViewingCurrentSemester) {
      _syncClassReminders();
    }
  }

  @override
  void _onConfirmedCoursesChanged() {
    if (_notificationsEnabled && _isViewingCurrentSemester) {
      _syncClassReminders();
    }
  }

  Future<void> _onNotificationsToggled(bool turnOn) async {
    if (!turnOn) {
      _setReminder(() => _notificationsEnabled = false);
      _syncClassReminders();
      await _reminderSettings.setEnabled(false);
      return;
    }

    final granted = await _notificationService.requestPermission();
    if (!mounted) return;
    if (!granted) {
      _setReminder(() => _reminderBlocked = true);
      return;
    }
    await _turnOnReminders();
  }

  Future<void> _turnOnReminders() async {
    _setReminder(() {
      _notificationsEnabled = true;
      _reminderBlocked = false;
    });
    _syncClassReminders();
    await _reminderSettings.setEnabled(true);
  }

  /// 강의시간 알림을 전부 취소하고, 켜져 있으면 지금 과목으로 다시 예약한다.
  Future<void> _syncClassReminders() async {
    try {
      await rescheduleClassReminders(
        _notificationService,
        _notificationsEnabled ? _reminderPlan : const [],
      );
    } catch (e) {
      debugPrint('[ClassReminder] 알림 예약 실패: $e');
    }
  }
}
