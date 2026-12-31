import 'package:flutter/material.dart';

import '../../../services/academic_schedule_service.dart';
import '../../../services/service_factory.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/school_break.dart';
import '../../../utils/weekday_labels.dart';
import '../../calendar/models/calendar_event.dart';
import '../../calendar/services/calendar_event_storage.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/word_text.dart';
import 'today_row.dart';

/// 홈의 "챙길 것"에 보여줄 일정 하나.
class UpcomingEvent {
  const UpcomingEvent({
    required this.title,
    required this.start,
    required this.end,
    this.startTime,
  });

  final String title;

  /// 날짜만 쓴다(시각은 [startTime]).
  final DateTime start;
  final DateTime end;
  final TimeOfDay? startTime;
}

/// 내가 만든 일정이고 아직 안 끝났는지. 끝나는 시각은 넣는 칸이 없어, 하루짜리
/// 일정은 시작하고 한 시간이 지나면 끝난 것으로 본다. 시각이 없으면 그날 내내 남는다.
bool _isMineLeft(CalendarEvent e, DateTime now) {
  if (!e.isUserEvent) return false;
  final d = e.endDate;
  if (DateTime(d.year, d.month, d.day + 1).compareTo(now) <= 0) return false;
  final oneDay = DateUtils.isSameDay(e.startDate, d);
  final start = oneDay ? e.startTime : null;
  if (e.endTime == null && start == null) return true;
  final end = e.endTime ?? start!;
  final hour = e.endTime == null ? end.hour + 1 : end.hour;
  return DateTime(d.year, d.month, d.day, hour, end.minute).isAfter(now);
}

/// 보여 줄 일정은 가까운 것부터 이만큼. 이틀 안에 챙길 일정은 더 있어도 모두 보여
/// 준다(마감을 놓치지 않게).
const int _minEvents = 2;

/// 내 일정과 학사일정에서 챙길 것을 급한 순서로 고른다. 이미 시작한 일정은 끝나는
/// 날, 아직인 일정은 시작하는 날이 가까운 순서라, 먼저 시작한 긴 일정이 오늘 약속을
/// 가리지 않는다. 끝난 일정과 이미 시작한 방학은 뺀다.
List<UpcomingEvent> pickUpcomingEvents({
  required List<CalendarEvent> mine,
  required List<AcademicScheduleItem> academic,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);

  final events = [
    for (final e in mine)
      if (_isMineLeft(e, now))
        UpcomingEvent(
          title: e.title,
          start: day(e.startDate),
          end: day(e.endDate),
          startTime: e.startTime,
        ),
    // 달을 넘는 일정은 두 달에서 모두 오므로 한 번만 남긴다.
    for (final e in {for (final e in academic) e.id: e}.values)
      if (!day(e.end).isBefore(today) &&
          !(isBreakPeriod(e.title) && !day(e.start).isAfter(today)))
        UpcomingEvent(title: e.title, start: day(e.start), end: day(e.end)),
  ];

  int minutes(UpcomingEvent e) =>
      (e.startTime?.hour ?? 0) * 60 + (e.startTime?.minute ?? 0);
  DateTime dueDay(UpcomingEvent e) => e.start.isBefore(today) ? e.end : e.start;
  events.sort((a, b) {
    final byDue = dueDay(a).compareTo(dueDay(b));
    if (byDue != 0) return byDue;
    // 둘 다 오늘이면 오늘 끝나는 일정보다 오늘 시작하는 일정이 먼저다.
    final byStart = b.start.compareTo(a.start);
    return byStart != 0 ? byStart : minutes(a).compareTo(minutes(b));
  });
  return [
    for (final (i, e) in events.indexed)
      if (i < _minEvents || isDueSoon(e.start, e.end, now)) e,
  ];
}

/// 왼쪽에 적는 때: "D-3", "오늘", 이미 시작한 여러 날 일정은 "진행 중".
String upcomingEventDday(UpcomingEvent e, DateTime now) =>
    ddayLabel(e.start, e.end, now);

/// [start]부터 [end]까지인 일정의 표시. "D-3", "오늘", 이미 시작했으면 끝나는 날에
/// 맞춰 "오늘까지", "내일까지", "진행 중".
String ddayLabel(DateTime start, DateTime end, DateTime now) {
  final days = _daysUntil(start, now);
  if (days > 0) return 'D-$days';
  if (days == 0) return '오늘';
  return switch (_daysUntil(end, now)) {
    0 => '오늘까지',
    1 => '내일까지',
    _ => '진행 중',
  };
}

/// 빨갛게 알릴 만큼 가까운지: 시작이나 끝이 이틀 안으로 남았을 때.
bool isDueSoon(DateTime start, DateTime end, DateTime now) {
  final toStart = _daysUntil(start, now);
  return (toStart >= 0 ? toStart : _daysUntil(end, now)) <= 2;
}

/// 색 칸에 적을 날짜. 진행 중이면 끝나는 날이다.
DateTime shownDay(DateTime start, DateTime end, DateTime now) =>
    _daysUntil(start, now) < 0 ? end : start;

/// 서머타임이 있는 곳에서도 하루가 줄지 않게 시각 대신 날짜로 센다.
int _daysUntil(DateTime day, DateTime now) => DateTime.utc(
  day.year,
  day.month,
  day.day,
).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

/// 제목 아래 날짜 줄: "11월 11일 수요일", 오늘 시각이 있으면 "14:00", 진행 중이면
/// "11월 12일까지".
String upcomingEventDate(UpcomingEvent e, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final t = e.startTime;
  if (e.start == today && t != null) {
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
  }
  return periodText(e.start, e.end, now);
}

/// 날짜 줄: "11월 11일 수요일", 이미 시작했으면 "11월 12일까지", 여러 날이면
/// "1월 6일부터 8일까지".
String periodText(DateTime start, DateTime end, DateTime now) {
  if (_daysUntil(start, now) < 0) return '${end.month}월 ${end.day}일까지';
  if (_daysUntil(start, end) < 0) {
    final last = start.month == end.month
        ? '${end.day}일'
        : '${end.month}월 ${end.day}일';
    return '${start.month}월 ${start.day}일부터 $last까지';
  }
  final weekday = weekdayLabelsMonFirst[start.weekday - 1];
  return '${start.month}월 ${start.day}일 $weekday요일';
}

/// 홈의 "챙길 것". 내 일정과 학사일정을 급한 순서로 보여 준다. 다 불러왔는데 없으면
/// 일정을 추가해 보라고 안내하고, 불러오는 중에는 그리지 않는다.
///
/// 학사일정은 이번 달·다음 달을 읽는다. 학사일정 서비스가 받은 목록을 하루 동안
/// 기기에 저장하므로 보통 학교에 다시 묻지 않는다.
class UpcomingEventList extends StatefulWidget {
  const UpcomingEventList({
    super.key,
    required this.now,
    required this.onTap,
    this.storage,
    this.schedule,
  });

  final DateTime now;
  final VoidCallback onTap;

  /// 테스트에서 바꿔 끼우려고 주입할 수 있다.
  final CalendarEventStorage? storage;
  final AcademicScheduleServiceBase? schedule;

  /// 학사일정을 못 받았을 때 다시 받아 보기까지의 간격.
  static const retryAfter = Duration(minutes: 10);

  @override
  State<UpcomingEventList> createState() => _UpcomingEventListState();
}

class _UpcomingEventListState extends State<UpcomingEventList> {
  bool _loaded = false;

  /// 처음 불러온 내 일정·학사일정. 시각이 바뀔 때마다 이 안에서 다시 고른다
  /// (서버에 다시 요청하지 않는다).
  List<CalendarEvent> _mine = const [];
  List<AcademicScheduleItem> _academic = const [];

  /// 학사일정을 못 받은 시각. [UpcomingEventList.retryAfter]가 지나면 다시 받는다.
  DateTime? _failedAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// 홈은 매 분 새 시각을 넘겨준다. 달이 바뀌었거나 지난번에 못 받았으면 다시 불러온다.
  @override
  void didUpdateWidget(UpcomingEventList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.now;
    final now = widget.now;
    final failedAt = _failedAt;
    if (before.year != now.year ||
        before.month != now.month ||
        (failedAt != null &&
            now.difference(failedAt) >= UpcomingEventList.retryAfter)) {
      _load();
    }
  }

  Future<void> _load() async {
    _failedAt = null;
    var mine = <CalendarEvent>[];
    try {
      mine = await (widget.storage ?? CalendarEventStorage()).loadAll();
    } catch (e) {
      debugPrint('[Home] 내 일정 읽기 실패: $e');
    }
    // 학사일정이 늦게 와도 내 일정은 먼저 보여 준다.
    if (mounted) setState(() => _mine = mine);

    final academic = <AcademicScheduleItem>[];
    final schedule = widget.schedule ?? ServiceFactory.academicSchedule();
    final now = widget.now;
    final next = DateTime(now.year, now.month + 1);
    for (final (y, m) in [(now.year, now.month), (next.year, next.month)]) {
      try {
        academic.addAll(await schedule.fetchMonth(y, m));
      } catch (e) {
        debugPrint('[Home] $y-$m 학사일정 읽기 실패: $e');
        _failedAt = now;
      }
    }

    if (!mounted) return;
    setState(() {
      _academic = academic;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now;
    final events = pickUpcomingEvents(
      mine: _mine,
      academic: _academic,
      now: now,
    );
    if (events.isEmpty && !_loaded) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TodayHeading('챙길 것'),
        if (events.isEmpty)
          Pressable(
            onTap: widget.onTap,
            pressedScale: 0.98,
            child: Container(
              color: Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 9),
              child: WordText(
                _failedAt == null ? '예정된 일정이 없어요' : '학사일정을 불러오지 못했어요',
                style: todayTitleStyle,
              ),
            ),
          ),
        for (final event in events) _row(event, now),
      ],
    );
  }

  Widget _row(UpcomingEvent event, DateTime now) {
    final due = isDueSoon(event.start, event.end, now);
    final when = upcomingEventDday(event, now);
    return TodayRow(
      when: when,
      whenColor: due ? UiColors.dueSoft : UiColors.ink,
      color: due ? UiColors.dueSoft : UiColors.ink,
      title: event.title,
      // 이틀 안이면 왼쪽만 봐도 알 수 있어, 시각이나 기간이 있을 때만 더 적는다.
      detail:
          when == '오늘까지' ||
              due && event.start == event.end && event.startTime == null
          ? null
          : upcomingEventDate(event, now),
      onTap: widget.onTap,
    );
  }
}
