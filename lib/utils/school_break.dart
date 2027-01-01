import '../services/academic_schedule_service.dart';

/// 지금이 방학인지 계절학기 기간인지.
enum SchoolBreakKind { vacation, seasonal }

/// 방학 또는 계절학기 기간 하나.
class SchoolBreak {
  const SchoolBreak(this.kind, {required this.year, required this.semester});

  final SchoolBreakKind kind;

  /// 계절학기 시간표를 물을 때 쓰는 연도와 학기 번호(여름 11, 겨울 22). 겨울은
  /// 새해가 되어도 시작한 해를 쓴다(학교 학기 목록: 202522 = 2025년 겨울).
  final int year;
  final int semester;

  bool get isSummer => semester == 11;
}

/// "겨울 계절학기 수강 신청"·"겨울 계절학기 성적 확정" 같은 일정은 빼고 기간
/// 자체를 뜻하는 제목만 맞춘다(띄어쓰기는 지우고 비교).
final _breakTitle = RegExp(r'^(여름|하계|겨울|동계)(방학|계절학기)$');

/// 학사일정 [items]에서 [date]가 들어 있는 방학·계절학기를 찾는다. 두 기간이
/// 겹치면 계절학기가 먼저다. 학기 중이면 null.
SchoolBreak? schoolBreakOn(List<AcademicScheduleItem> items, DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  SchoolBreak? vacation;
  for (final item in items) {
    if (day.isBefore(item.start) || day.isAfter(item.end)) continue;
    final match = _breakTitle.firstMatch(
      item.title.replaceAll(RegExp(r'\s'), ''),
    );
    if (match == null) continue;
    final summer = match.group(1) == '여름' || match.group(1) == '하계';
    final seasonal = match.group(2) == '계절학기';
    final found = SchoolBreak(
      seasonal ? SchoolBreakKind.seasonal : SchoolBreakKind.vacation,
      year: item.start.year,
      semester: summer ? 11 : 22,
    );
    if (seasonal) return found;
    vacation = found;
  }
  return vacation;
}

/// [date]가 정규 학기 수업을 하는 기간인지(공휴일은 따로 [holidayOn]으로 본다).
/// 그 달 학사일정에 방학이 적혀 있지 않으면(못 받았거나 아직 안 올라왔으면)
/// 보통 방학인 6월 22일~8월, 12월 21일~2월을 방학으로 본다.
bool isRegularClassPeriod(List<AcademicScheduleItem> items, DateTime date) {
  if (schoolBreakOn(items, date) != null) return false;
  final first = DateTime(date.year, date.month);
  final last = DateTime(date.year, date.month + 1, 0);
  final known = items.any(
    (i) =>
        isBreakPeriod(i.title) &&
        !i.start.isAfter(last) &&
        !i.end.isBefore(first),
  );
  return known ||
      switch (date.month) {
        1 || 2 || 7 || 8 => false,
        6 => date.day < 22,
        12 => date.day < 21,
        _ => true,
      };
}

/// [date]가 수업을 쉬는 공휴일이면 그 이름. 근로자의 날은 수업이 있을 수 있어 뺀다.
String? holidayOn(List<AcademicScheduleItem> items, DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  for (final item in items) {
    if (day.isBefore(item.start) || day.isAfter(item.end)) continue;
    if (isHoliday(item.title) && !item.title.startsWith('근로자')) {
      return item.title;
    }
  }
  return null;
}

/// 공휴일 이름인지.
bool isHoliday(String title) =>
    RegExp('^(신정|설날|추석|성탄절|크리스마스|.*공휴일|(삼일|광복|개천|현충|한글|근로자|어린이|석가탄신|부처님).*)')
        .hasMatch(title);

/// [date] 뒤에 시작하는 가장 가까운 방학의 첫날. 모르면 null.
({DateTime start, bool summer})? nextVacation(
  List<AcademicScheduleItem> items,
  DateTime date,
) {
  ({DateTime start, bool summer})? found;
  for (final item in items) {
    final match = _breakTitle.firstMatch(
      item.title.replaceAll(RegExp(r'\s'), ''),
    );
    if (match?.group(2) != '방학' || !item.start.isAfter(date)) continue;
    if (found != null && !item.start.isBefore(found.start)) continue;
    final season = match!.group(1);
    found = (start: item.start, summer: season == '여름' || season == '하계');
  }
  return found;
}

/// 학사일정의 "겨울방학"·"겨울 계절학기"처럼 기간 자체를 뜻하는 제목인지.
bool isBreakPeriod(String title) =>
    _breakTitle.hasMatch(title.replaceAll(RegExp(r'\s'), ''));

/// [date]가 들어 있는 방학(계절학기 말고)의 첫날과 마지막 날. 없으면 null.
({DateTime start, DateTime end})? vacationOn(
  List<AcademicScheduleItem> items,
  DateTime date,
) {
  final day = DateTime(date.year, date.month, date.day);
  for (final item in items) {
    final title = item.title.replaceAll(RegExp(r'\s'), '');
    if (_breakTitle.firstMatch(title)?.group(2) != '방학') continue;
    if (day.isBefore(item.start) || day.isAfter(item.end)) continue;
    return (start: item.start, end: item.end);
  }
  return null;
}
