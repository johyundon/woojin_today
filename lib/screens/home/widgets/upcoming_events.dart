import 'package:flutter/material.dart';

import '../../../services/academic_schedule_service.dart';
import '../../../services/service_factory.dart';
import '../../../utils/school_break.dart';
import '../../../utils/weekday_labels.dart';
import '../../calendar/models/calendar_event.dart';
import '../../calendar/services/calendar_event_storage.dart';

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

/// 챙길 것이 없는 공휴일인지. 같은 날 다른 일정이 있으면 그것을 먼저 보여 준다.
bool isHoliday(String title) =>
    RegExp('^(신정|설날|추석|성탄절|크리스마스|.*공휴일|(삼일|광복|개천|현충|한글|근로자|어린이|석가탄신).*)')
        .hasMatch(title);

/// 홈의 작은 칸 하나에 담을 일정. [more]는 같은 칸에 다 못 적은 일정의 수.
typedef UpcomingGroup = ({String label, String title, int more});

/// [events]를 같은 때끼리 묶어 칸 [slots]개에 나눠 담는다. 칸이 남으면 같은 때의 다음
/// 일정을 따로 보여 주고, 모자라면 이틀 안에 챙길 나머지를 마지막 칸의 수에 더해
/// 마감을 놓치지 않게 한다. 같은 때라면 공휴일은 뒤로 미룬다.
List<UpcomingGroup> groupUpcoming(
  List<UpcomingEvent> events,
  DateTime now, {
  required int slots,
}) {
  final groups = <String, List<UpcomingEvent>>{};
  for (final holiday in [false, true]) {
    for (final e in events) {
      final group = groups.putIfAbsent(_whenKey(e, now), () => []);
      if (isHoliday(e.title) == holiday) group.add(e);
    }
  }
  final shown = groups.values.take(slots).toList();
  while (shown.isNotEmpty && shown.length < slots) {
    final last = shown.last;
    if (last.length < 2) break;
    shown.last = [last.first];
    shown.add(last.sublist(1));
  }
  final hidden = [
    for (final g in groups.values.skip(slots))
      for (final e in g)
        if (isDueSoon(e.start, e.end, now)) e,
  ].length;
  return [
    for (final (i, g) in shown.indexed)
      (
        label: whenLabel(g.first, now),
        title: g.first.title,
        more: g.length - 1 + (i == slots - 1 ? hidden : 0),
      ),
  ];
}

/// "내일", "9일 뒤", "오늘 14:00". 여러 날 이어지면 "내일부터", 이미 시작했으면
/// "오늘까지"처럼 끝나는 때.
String whenLabel(UpcomingEvent e, DateTime now) {
  final starts = _daysUntil(e.start, now) > 0 && e.end.isAfter(e.start);
  return '${_whenKey(e, now)}${starts ? '부터' : ''}';
}

/// 같은 때의 일정끼리 묶는 말. 시작하는 날이 같으면 하루짜리와 긴 일정을 함께 묶는다.
String _whenKey(UpcomingEvent e, DateTime now) {
  final days = _daysUntil(e.start, now);
  if (days == 0 && e.start == e.end) {
    final t = e.startTime;
    return t == null
        ? '오늘'
        : '오늘 ${t.hour}:${t.minute.toString().padLeft(2, '0')}';
  }
  if (days > 0) {
    return switch (days) {
      1 => '내일',
      2 => '모레',
      _ => '$days일 뒤',
    };
  }
  return switch (_daysUntil(e.end, now)) {
    0 => '오늘까지',
    1 => '내일까지',
    _ => '${e.end.month}월 ${e.end.day}일까지',
  };
}

/// 내 일정과 학사일정을 읽어 급한 순서로 [builder]에 넘긴다.
///
/// 학사일정은 이번 달·다음 달을 읽는다. 학사일정 서비스가 받은 목록을 하루 동안
/// 기기에 저장하므로 보통 학교에 다시 묻지 않는다.
class UpcomingEvents extends StatefulWidget {
  const UpcomingEvents({
    super.key,
    required this.now,
    required this.builder,
    this.storage,
    this.schedule,
  });

  final DateTime now;
  final Widget Function(BuildContext context, List<UpcomingEvent> events)
  builder;

  /// 테스트에서 바꿔 끼우려고 주입할 수 있다.
  final CalendarEventStorage? storage;
  final AcademicScheduleServiceBase? schedule;

  /// 학사일정을 못 받았을 때 다시 받아 보기까지의 간격.
  static const retryAfter = Duration(minutes: 10);

  @override
  State<UpcomingEvents> createState() => _UpcomingEventsState();
}

class _UpcomingEventsState extends State<UpcomingEvents> {
  /// 처음 불러온 내 일정·학사일정. 시각이 바뀔 때마다 이 안에서 다시 고른다
  /// (서버에 다시 요청하지 않는다).
  List<CalendarEvent> _mine = const [];
  List<AcademicScheduleItem> _academic = const [];

  /// 학사일정을 못 받은 시각. [UpcomingEvents.retryAfter]가 지나면 다시 받는다.
  DateTime? _failedAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// 홈은 매 분 새 시각을 넘겨준다. 달이 바뀌었거나 지난번에 못 받았으면 다시 불러온다.
  @override
  void didUpdateWidget(UpcomingEvents oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.now;
    final now = widget.now;
    final failedAt = _failedAt;
    if (before.year != now.year ||
        before.month != now.month ||
        (failedAt != null &&
            now.difference(failedAt) >= UpcomingEvents.retryAfter)) {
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
    setState(() => _academic = academic);
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    pickUpcomingEvents(mine: _mine, academic: _academic, now: widget.now),
  );
}
