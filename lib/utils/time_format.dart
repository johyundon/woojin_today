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
