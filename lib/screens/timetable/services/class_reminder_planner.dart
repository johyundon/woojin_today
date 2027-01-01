import '../../campus_map/models/room_building.dart';
import '../../../services/academic_schedule_service.dart';
import '../../../services/class_schedule_parser.dart';
import '../../../services/notification_service.dart';
import '../../../utils/current_semester.dart';
import '../../../utils/school_break.dart';
import '../../../utils/time_format.dart';
import '../models/planned_course.dart';

/// 수업 시작 몇 분 전에 알림을 울릴지.
const int classReminderLeadMinutes = 10;

/// 한 번에 예약해 두는 알림 수. iOS는 앱 하나에 예약 알림을 64건까지만 받아서
/// 일정 알림 자리를 남긴다. 일주일에 10번 수업이면 4주 치이고, 앱을 열 때마다
/// 다시 채운다.
const int maxPlannedClassReminders = 40;

/// 매주 있는 수업의 알림 1건. 한 과목이 여러 요일에 있으면 요일마다 1건씩.
class ClassReminder {
  const ClassReminder({
    required this.id,
    required this.title,
    required this.body,
    required this.weekday,
    required this.minutesOfDay,
  });

  /// 예약/취소에 쓰는 고유 키("과목코드-분반-요일-시작분").
  final String id;
  final String title;
  final String body;

  /// [DateTime.weekday] 기준(1=월 ... 7=일).
  final int weekday;

  /// 알림이 울릴 시각(자정부터 몇 분째).
  final int minutesOfDay;
}

/// [courses]의 시간표 원문을 읽어 요일별 알림 목록을 만든다. 시간표 원문이
/// 없거나(시간 미정) 알림 시각이 전날로 넘어가는 과목은 건너뛴다.
List<ClassReminder> buildClassReminders(
  List<PlannedCourse> courses, {
  int leadMinutes = classReminderLeadMinutes,
}) {
  final reminders = <ClassReminder>[];
  for (final course in courses) {
    for (final slot in parseRawSchedule(course.rawSchedule)) {
      final minutes = slot.startMinutes - leadMinutes;
      if (minutes < 0) continue;

      final place = shortRoom(
        roomAtTime(
          course.room,
          course.rawSchedule,
          day: slot.day,
          startMinutes: slot.startMinutes,
          endMinutes: slot.endMinutes,
        ),
      );
      final room = place.isEmpty ? '' : ' · $place';
      reminders.add(
        ClassReminder(
          id: '${course.key}-${slot.day.index + 1}-${slot.startMinutes}',
          title: '${course.courseName} 수업 $leadMinutes분 전',
          body: '${formatMinutesAsTime(slot.startMinutes)} 시작$room',
          weekday: slot.day.index + 1,
          minutesOfDay: minutes,
        ),
      );
    }
  }
  return reminders;
}

/// 날짜까지 정해진 알림 1건.
typedef PlannedClassReminder = ({ClassReminder reminder, DateTime at});

/// [now]부터 다음 달 말까지 실제로 수업이 있는 날의 알림만 이른 순서로 고른다.
///
/// 매주 반복으로 예약하면 앱을 열지 않는 동안 종강한 뒤에도 계속 울려서, 날짜마다
/// 한 번씩 울리게 예약한다. 방학과 공휴일은 [schedule](학사일정)로 빼고, 계절학기
/// 기간에는 [seasonal] 과목만 울린다. [term]은 [now]의 학기 과목이라 그 학기에
/// 드는 날에만 쓴다.
List<PlannedClassReminder> planClassReminders({
  required List<PlannedCourse> term,
  List<PlannedCourse> seasonal = const [],
  required List<AcademicScheduleItem> schedule,
  required DateTime now,
}) {
  final termReminders = buildClassReminders(term);
  final seasonalReminders = buildClassReminders(seasonal);
  final plan = <PlannedClassReminder>[];
  for (final day in _planDays(now)) {
    if (holidayOn(schedule, day) != null) continue;
    final reminders = _isTermDay(schedule, day, now)
        ? termReminders
        : schoolBreakOn(schedule, day)?.kind == SchoolBreakKind.seasonal
        ? seasonalReminders
        : const <ClassReminder>[];
    for (final r in reminders) {
      if (r.weekday != day.weekday) continue;
      final at = DateTime(day.year, day.month, day.day, 0, r.minutesOfDay);
      if (at.isAfter(now)) plan.add((reminder: r, at: at));
    }
  }
  plan.sort((a, b) => a.at.compareTo(b.at));
  return plan.take(maxPlannedClassReminders).toList();
}

/// 다음 달 말까지 [now]의 학기 수업이 있는 날이 남아 있는지.
bool hasTermDayAhead(List<AcademicScheduleItem> schedule, DateTime now) =>
    _planDays(now).any((day) => _isTermDay(schedule, day, now));

bool _isTermDay(
  List<AcademicScheduleItem> schedule,
  DateTime day,
  DateTime now,
) =>
    estimateCurrentSemester(day) == estimateCurrentSemester(now) &&
    isRegularClassPeriod(schedule, day);

/// 오늘부터 다음 달 말까지. 학사일정을 이번 달과 다음 달만 받아 두기 때문이다.
Iterable<DateTime> _planDays(DateTime now) sync* {
  final end = DateTime(now.year, now.month + 2);
  for (
    var day = DateTime(now.year, now.month, now.day);
    day.isBefore(end);
    day = DateTime(day.year, day.month, day.day + 1)
  ) {
    yield day;
  }
}

/// 지금 진행 중인 예약. 없으면 null.
Future<void>? _running;

/// 강의시간 알림을 전부 취소하고 [plan]대로 다시 예약한다. 홈과 시간표가 함께
/// 바꾸거나 과목이 연달아 바뀌어도 섞이지 않게, 앞의 예약이 끝난 뒤에 시작한다.
Future<void> rescheduleClassReminders(
  NotificationService notifications,
  List<PlannedClassReminder> plan,
) async {
  final run = _replaceAll(_running, notifications, plan);
  _running = run;
  try {
    await run;
  } finally {
    if (identical(_running, run)) _running = null;
  }
}

Future<void> _replaceAll(
  Future<void>? previous,
  NotificationService notifications,
  List<PlannedClassReminder> plan,
) async {
  try {
    await previous;
  } catch (_) {
    // 앞의 예약이 실패한 것은 그쪽에서 적는다.
  }
  await notifications.cancelAllClassReminders();
  for (final (:reminder, :at) in plan) {
    await notifications.scheduleClassReminder(
      eventId: '${reminder.id}-${at.year}-${at.month}-${at.day}',
      title: reminder.title,
      body: reminder.body,
      at: at,
    );
  }
}
