/// 자정(00:00)부터 [minutes]분 지난 시각을 "HH:MM" 형태로 변환한다.
/// 예: 90 -> "01:30".
String formatMinutesAsTime(int minutes) {
  final h = (minutes ~/ 60).toString().padLeft(2, '0');
  final m = (minutes % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

/// 자정부터 [minutes]분 지난 시각을 "15시 20분", "9시"처럼 적는다. 시간표와
/// 이어지는 화면은 모두 24시간으로 적는다(사용자 요청, 2027-01-01).
String koreanTime(int minutes) {
  final minute = minutes % 60;
  return '${minutes ~/ 60}시${minute == 0 ? '' : ' $minute분'}';
}

/// 자정부터 [minutes]분 지난 시각을 짧게: "9:00", "13:30".
String shortTime(int minutes) =>
    '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';

/// 수업 시간을 "13:30~14:59"처럼 적는다.
String timeRange(int start, int end) => '${shortTime(start)}~${shortTime(end)}';
