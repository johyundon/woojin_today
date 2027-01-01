import 'package:daejin_app/screens/timetable/models/planned_course.dart';
import 'package:daejin_app/screens/timetable/services/class_reminder_planner.dart';
import 'package:daejin_app/services/academic_schedule_service.dart';
import 'package:flutter_test/flutter_test.dart';

PlannedCourse _course(String schedule, {String room = '인문관 302'}) {
  return PlannedCourse(
    courseCode: '565013',
    section: '01',
    courseName: '일본어회화',
    courseType: '교양',
    credit: 2,
    targetGrade: '전체',
    professor: '홍길동',
    rawSchedule: schedule,
    room: room,
    enrollmentRatio: '0/30',
  );
}

void main() {
  group('buildClassReminders', () {
    test('수업 시작 10분 전 시각으로 요일마다 1건씩 만든다', () {
      final reminders = buildClassReminders([
        _course('월11:30-13:30 수09:00-10:00'),
      ]);

      expect(reminders.length, 2);
      expect(reminders[0].weekday, DateTime.monday);
      expect(reminders[0].minutesOfDay, 11 * 60 + 20);
      expect(reminders[0].title, '일본어회화 수업 10분 전');
      expect(reminders[0].body, '11:30 시작 · 인문관 302');
      expect(reminders[1].weekday, DateTime.wednesday);
      expect(reminders[1].minutesOfDay, 8 * 60 + 50);
      expect(reminders[0].id == reminders[1].id, isFalse);
    });

    test('시간표 원문이 없으면 알림도 없다', () {
      expect(buildClassReminders([_course('')]), isEmpty);
    });
  });

  group('planClassReminders', () {
    AcademicScheduleItem item(DateTime start, DateTime end, String title) =>
        AcademicScheduleItem(start: start, end: end, title: title);
    final schedule = [
      item(DateTime(2026, 12, 21), DateTime(2027, 2, 28), '겨울방학'),
      item(DateTime(2026, 12, 21), DateTime(2027, 1, 12), '겨울 계절학기'),
      item(DateTime(2026, 11, 11), DateTime(2026, 11, 11), '대체공휴일'),
      item(DateTime(2027, 1, 1), DateTime(2027, 1, 1), '신정'),
    ];
    List<DateTime> plan(
      DateTime now, {
      String term = '',
      String seasonal = '',
      List<AcademicScheduleItem>? items,
    }) => [
      for (final p in planClassReminders(
        term: [_course(term)],
        seasonal: [_course(seasonal)],
        schedule: items ?? schedule,
        now: now,
      ))
        p.at,
    ];

    test('이미 지난 시각은 빼고 이른 순서로 고른다', () {
      expect(
        plan(DateTime(2026, 12, 16, 9), term: '수09:00-10:00 목11:00-12:00'),
        [DateTime(2026, 12, 17, 10, 50)],
      );
    });

    test('종강한 뒤와 공휴일은 뺀다', () {
      final days = plan(DateTime(2026, 11, 1), term: '수10:00-11:00');
      expect(days, isNot(contains(DateTime(2026, 11, 11, 9, 50))));
      expect(days.first, DateTime(2026, 11, 4, 9, 50));
      expect(days.last, DateTime(2026, 12, 16, 9, 50));
    });

    test('계절학기에는 계절학기 과목만, 끝나는 날까지 울린다', () {
      expect(
        plan(
          DateTime(2026, 12, 28),
          term: '월10:00-11:00',
          seasonal: '금13:00-14:00 화13:00-14:00',
        ),
        [
          DateTime(2026, 12, 29, 12, 50),
          // 1월 1일 금요일은 신정.
          DateTime(2027, 1, 5, 12, 50),
          DateTime(2027, 1, 8, 12, 50),
          DateTime(2027, 1, 12, 12, 50),
        ],
      );
    });

    test('학사일정을 못 받아도 보통 방학인 때에는 울리지 않는다', () {
      const all = '월10:00-11:00 화10:00-11:00 수10:00-11:00';
      expect(plan(DateTime(2026, 12, 15), term: all, items: const []), [
        DateTime(2026, 12, 15, 9, 50),
        DateTime(2026, 12, 16, 9, 50),
      ]);
      expect(plan(DateTime(2027, 1, 4), term: all, items: const []), isEmpty);
      expect(plan(DateTime(2027, 7, 5), term: all, items: const []), isEmpty);
      // 2월에는 3월 수업부터, 학기 중에는 그대로 울린다.
      expect(
        plan(DateTime(2027, 2, 20), term: all, items: const []).first,
        DateTime(2027, 3, 1, 9, 50),
      );
      expect(
        plan(DateTime(2026, 10, 5), term: all, items: const []),
        isNotEmpty,
      );
    });

    test('1학기 과목을 2학기에 울리지 않는다', () {
      final early = [
        item(DateTime(2026, 6, 22), DateTime(2026, 8, 25), '여름방학'),
      ];
      expect(
        plan(DateTime(2026, 7, 20), term: '수10:00-11:00', items: early),
        isEmpty,
      );
      expect(
        plan(DateTime(2026, 8, 3), term: '수10:00-11:00', items: early).first,
        DateTime(2026, 8, 26, 9, 50),
      );
    });

    test('한 번에 정해진 수까지만 예약한다', () {
      expect(
        plan(
          DateTime(2026, 10, 1),
          term: '월09:00-10:00 화09:00-10:00 수09:00-10:00 목09:00-10:00 금09:00-10:00',
        ),
        hasLength(maxPlannedClassReminders),
      );
    });
  });
}
