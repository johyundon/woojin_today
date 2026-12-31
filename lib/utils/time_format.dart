/// 자정(00:00)부터 [minutes]분 지난 시각을 "HH:MM" 형태로 변환한다.
/// 예: 90 -> "01:30".
String formatMinutesAsTime(int minutes) {
  final h = (minutes ~/ 60).toString().padLeft(2, '0');
  final m = (minutes % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

/// 자정부터 [minutes]분 지난 시각을 "오후 3시 20분", "오전 9시"처럼 적는다.
String koreanTime(int minutes) {
  final hour = minutes ~/ 60;
  final minute = minutes % 60;
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '${hour < 12 ? '오전' : '오후'} $h시${minute == 0 ? '' : ' $minute분'}';
}

/// 자정부터 [minutes]분 지난 시각을 12시간으로 짧게: "9:00", "1:30".
String shortTime(int minutes) {
  final hour = minutes ~/ 60 % 12;
  final minute = (minutes % 60).toString().padLeft(2, '0');
  return '${hour == 0 ? 12 : hour}:$minute';
}

/// 수업 시간을 "오후 1:30~2:59", "오전 11:30~오후 1:29"처럼 적는다.
String koreanTimeRange(int start, int end) {
  String half(int m) => m < 12 * 60 ? '오전' : '오후';
  // 낮 12시에 끝나는 수업은 "오전 10:45~12:00"만으로 분명하다.
  final same = half(start) == half(end) || end == 12 * 60;
  return '${half(start)} ${shortTime(start)}~'
      '${same ? '' : '${half(end)} '}${shortTime(end)}';
}
