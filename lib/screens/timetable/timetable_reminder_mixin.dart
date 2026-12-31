part of 'timetable_screen.dart';

/// "강의시간 알림" 토글과 실제 로컬 알림 예약을 맡는다.
///
/// 켜져 있는 동안은 그리드의 과목([_confirmedCourses])이 바뀔 때마다 강의시간
/// 알림을 전부 취소하고 지금 과목으로 다시 예약한다(수업 10분 전, 매주 반복).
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

  /// 알림 창에 적는 설명: 막혔으면 이유를, 켜졌으면 다음에 언제 울리는지.
  String get _reminderDetail {
    if (_reminderBlocked) return '폰 설정에서 이 앱의 알림이 막혀 있어요.';
    final breakCourses = SessionCache.breakCourses;
    final resting = breakCourses != null && breakCourses.isEmpty;
    if (!_notificationsEnabled) {
      return resting ? '지금은 방학이라, 켜 두면 개강한 뒤부터 울려요.' : '지금은 꺼져 있어요.';
    }
    if (resting) return '지금은 방학이라 쉬고, 개강하면 다시 울려요.';
    final reminders = buildClassReminders(
      breakCourses?.map(PlannedCourse.fromCatalogItem).toList() ??
          _confirmedCourses,
    );
    if (reminders.isEmpty) return '시간표에 과목을 넣으면 그때부터 울려요.';
    final now = _now();
    DateTime at(ClassReminder r) =>
        nextWeeklyOccurrence(now, r.weekday, r.minutesOfDay);
    final next = reminders.reduce((a, b) => at(b).isBefore(at(a)) ? b : a);
    final time = at(next);
    final day = DateUtils.isSameDay(time, now)
        ? '오늘'
        : '${weekdayLabelsMonFirst[next.weekday - 1]}요일';
    return '다음 알림은 $day ${koreanTime(next.minutesOfDay)}에 울려요.';
  }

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

  /// 취소·예약을 순서대로 하나씩 처리하기 위한 대기열. 과목이 연달아 바뀌어도
  /// 앞의 예약이 끝난 뒤 다음 예약을 하므로 결과가 섞이지 않는다.
  Future<void> _reminderQueue = Future.value();

  Future<void> _loadReminderSetting() async {
    _lifecycle; // 앱으로 돌아올 때를 듣기 시작한다.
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
  void _syncClassReminders() {
    final enabled = _notificationsEnabled;
    // 방학에는 화면에 보이는 지난 학기 과목 대신 계절학기 과목으로만 울린다.
    final breakCourses = SessionCache.breakCourses;
    final onBreak = breakCourses != null;
    final courses =
        breakCourses?.map(PlannedCourse.fromCatalogItem).toList() ??
        _confirmedCourses;
    final now = _now();
    _reminderQueue = _reminderQueue.then((_) async {
      try {
        await rescheduleClassReminders(
          _notificationService,
          enabled ? courses : const [],
          now,
        );
        // 방학에 켰으면 개강한 뒤 홈이 학기 과목으로 다시 예약하게 표시해 둔다.
        if (enabled && onBreak) await _reminderSettings.setPaused(true);
      } catch (e) {
        debugPrint('[ClassReminder] 알림 예약 실패: $e');
      }
    });
  }
}
