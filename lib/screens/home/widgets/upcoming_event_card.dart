import 'package:flutter/material.dart';

import '../../../services/academic_schedule_service.dart';
import '../../../services/service_factory.dart';
import '../../../theme/sky_colors.dart';
import '../../../utils/weekday_labels.dart';
import '../../calendar/models/calendar_event.dart';
import '../../calendar/services/calendar_event_storage.dart';
import 'home_mini_card.dart';

/// 홈 카드에 보여줄 일정 하나.
class UpcomingEvent {
  const UpcomingEvent({
    required this.title,
    required this.start,
    required this.end,
    this.startTime,
    this.more = 0,
  });

  final String title;

  /// 날짜만 쓴다(시각은 [startTime]).
  final DateTime start;
  final DateTime end;
  final TimeOfDay? startTime;

  /// 이 일정을 보여 주는 날에 함께 있는 다른 일정 수.
  final int more;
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

/// 가장 급한 일정을 고른다. 이미 시작한 일정은 끝나는 날, 아직인 일정은 시작하는
/// 날이 오늘과 가까운 순서라, 먼저 시작한 긴 일정이 오늘 약속을 가리지 않는다.
/// 내가 만든 일정이 있으면 그중에서, 없으면 학사일정 중에서 고른다(학사일정은 위쪽 배너에도 나오므로 내 일정이 먼저).
/// 이미 끝난 일정은 빼고, 진행 중인 일정도 고를 수 있다.
UpcomingEvent? pickUpcomingEvent({
  required List<CalendarEvent> mine,
  required List<AcademicScheduleItem> academic,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);

  final myUpcoming = [
    for (final e in mine)
      if (_isMineLeft(e, now))
        UpcomingEvent(
          title: e.title,
          start: day(e.startDate),
          end: day(e.endDate),
          startTime: e.startTime,
        ),
  ];
  final pool = myUpcoming.isNotEmpty
      ? myUpcoming
      : [
          // 달을 넘는 일정은 두 달에서 모두 오므로 한 번만 남긴다.
          for (final e in {for (final e in academic) e.id: e}.values)
            if (!day(e.end).isBefore(today))
              UpcomingEvent(
                title: e.title,
                start: day(e.start),
                end: day(e.end),
              ),
        ];
  if (pool.isEmpty) return null;

  int minutes(UpcomingEvent e) =>
      (e.startTime?.hour ?? 0) * 60 + (e.startTime?.minute ?? 0);
  DateTime dueDay(UpcomingEvent e) => e.start.isBefore(today) ? e.end : e.start;
  pool.sort((a, b) {
    final byDue = dueDay(a).compareTo(dueDay(b));
    if (byDue != 0) return byDue;
    // 둘 다 오늘이면 오늘 끝나는 일정보다 오늘 시작하는 일정이 먼저다.
    final byStart = b.start.compareTo(a.start);
    return byStart != 0 ? byStart : minutes(a).compareTo(minutes(b));
  });
  final first = pool.first;
  final shownDay = first.start.isBefore(today) ? today : first.start;
  return UpcomingEvent(
    title: first.title,
    start: first.start,
    end: first.end,
    startTime: first.startTime,
    more: pool
        .skip(1)
        .where((e) => !e.start.isAfter(shownDay) && !e.end.isBefore(shownDay))
        .length,
  );
}

/// 카드의 큰 글씨: "D-3", "오늘", 이미 시작한 여러 날 일정은 "진행 중".
String upcomingEventDday(UpcomingEvent e, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  if (e.start.isAfter(today)) {
    // 서머타임이 있는 곳에서도 하루가 줄지 않게 시각 대신 날짜로 센다.
    final days = DateTime.utc(
      e.start.year,
      e.start.month,
      e.start.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
    return 'D-$days';
  }
  return e.start == today ? '오늘' : '진행 중';
}

/// 카드의 날짜 줄: "11월 11일 수요일", 오늘 시각이 있으면 "14:00", 진행 중이면
/// "11월 12일까지".
String upcomingEventDate(UpcomingEvent e, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final t = e.startTime;
  if (e.start == today && t != null) {
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
  }
  if (e.start.isBefore(today)) return '${e.end.month}월 ${e.end.day}일까지';
  final weekday = weekdayLabelsMonFirst[e.start.weekday - 1];
  return '${e.start.month}월 ${e.start.day}일 $weekday요일';
}

/// 다가오는 일정 카드. D-day를 크게 보여 준다. 내 일정 → 학사일정 순으로
/// 가장 가까운 일정을 보여주고, 없으면 일정을 추가해 보라고 안내한다.
///
/// 학사일정은 이번 달·다음 달을 읽는다. 학사일정 서비스는 받은 목록을 하루 동안
/// 기기에 저장하므로, 위쪽 배너가 이미 받았으면 학교에 다시 묻지 않는다.
class UpcomingEventCard extends StatefulWidget {
  const UpcomingEventCard({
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
  State<UpcomingEventCard> createState() => _UpcomingEventCardState();
}

class _UpcomingEventCardState extends State<UpcomingEventCard> {
  UpcomingEvent? _event;

  /// 처음 불러온 내 일정·학사일정. 시각이 바뀔 때마다 이 안에서 다시 고른다
  /// (서버에 다시 요청하지 않는다).
  List<CalendarEvent> _mine = const [];
  List<AcademicScheduleItem> _academic = const [];

  /// 학사일정을 못 받은 시각. [retryAfter]가 지나면 다시 받는다.
  DateTime? _failedAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// 홈은 매 분 새 시각을 넘겨준다. 일정이 끝나면 다음 일정이 보이도록 받아 둔
  /// 목록에서 다시 고르고, 달이 바뀌었거나 내 일정이 방금 다 끝났으면 학사일정까지
  /// 다시 불러온다.
  @override
  void didUpdateWidget(UpcomingEventCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.now;
    final now = widget.now;
    final failedAt = _failedAt;
    bool mineLeft(DateTime at) => _mine.any((e) => _isMineLeft(e, at));
    if (before.year != now.year ||
        before.month != now.month ||
        (mineLeft(before) && !mineLeft(now)) ||
        (failedAt != null &&
            now.difference(failedAt) >= UpcomingEventCard.retryAfter)) {
      _load();
    } else if (before != now) {
      setState(() {
        _event = pickUpcomingEvent(mine: _mine, academic: _academic, now: now);
      });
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

    final academic = <AcademicScheduleItem>[];
    if (!mine.any((e) => _isMineLeft(e, widget.now))) {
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
    }

    if (!mounted) return;
    setState(() {
      _mine = mine;
      _academic = academic;
      _event = pickUpcomingEvent(
        mine: mine,
        academic: academic,
        now: widget.now,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;
    if (event == null) {
      return HomeMiniCard(
        onTap: widget.onTap,
        footer: const Text(
          '눌러서 추가해 보세요',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: HomeMiniCard.subStyle,
        ),
        children: const [
          Text('다가오는 일정', style: HomeMiniCard.labelStyle),
          SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '예정된 일정이\n없어요',
              style: TextStyle(
                color: SkyColors.navy,
                fontSize: 20,
                height: 1.35,
                letterSpacing: -0.6,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      );
    }
    return HomeMiniCard(
      onTap: widget.onTap,
      children: [
        Text(
          event.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: HomeMiniCard.labelStyle,
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            upcomingEventDday(event, widget.now),
            maxLines: 1,
            style: const TextStyle(
              color: SkyColors.navy,
              fontSize: 40,
              height: 1.2,
              letterSpacing: -2,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          upcomingEventDate(event, widget.now),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: HomeMiniCard.subStyle,
        ),
        if (event.more > 0)
          Text(
            '일정 ${event.more}개 더 있어요',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: HomeMiniCard.subStyle,
          ),
      ],
    );
  }
}
