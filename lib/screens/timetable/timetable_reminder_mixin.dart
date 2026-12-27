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

  /// 취소·예약을 순서대로 하나씩 처리하기 위한 대기열. 과목이 연달아 바뀌어도
  /// 앞의 예약이 끝난 뒤 다음 예약을 하므로 결과가 섞이지 않는다.
  Future<void> _reminderQueue = Future.value();

  Future<void> _loadReminderSetting() async {
    final enabled = await _reminderSettings.isEnabled();
    if (!mounted || !enabled) return;
    setState(() => _notificationsEnabled = true);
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
      setState(() => _notificationsEnabled = false);
      _syncClassReminders();
      await _reminderSettings.setEnabled(false);
      if (!mounted) return;
      showTopBanner(
        context,
        icon: Icons.notifications_off_rounded,
        title: '강의시간 알림을 껐어요',
        message: '예약해 둔 수업 알림을 모두 지웠어요.',
      );
      return;
    }

    final granted = await _notificationService.requestPermission();
    if (!mounted) return;
    if (!granted) {
      showTopBanner(
        context,
        icon: Icons.notifications_paused_rounded,
        title: '알림 권한이 꺼져 있어요',
        message: '설정에서 알림 권한을 허용해 주세요.',
      );
      return;
    }

    setState(() => _notificationsEnabled = true);
    _syncClassReminders();
    await _reminderSettings.setEnabled(true);
    if (!mounted) return;
    showTopBanner(
      context,
      icon: Icons.notifications_active_rounded,
      title: '강의시간 알림을 켰어요',
      message: SessionCache.breakCourses?.isEmpty ?? false
          ? '방학에는 쉬고, 개강하면 다시 알려드릴게요.'
          : _confirmedCourses.isEmpty
          ? '시간표에 과목을 넣으면 수업 $classReminderLeadMinutes분 전에 알려드릴게요.'
          : '수업 시작 $classReminderLeadMinutes분 전에 알려드릴게요.',
    );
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
