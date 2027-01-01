/// 학교 자료의 이수구분 줄임말을 그대로 읽을 수 있는 이름으로 바꾼다.
/// "전선" → "전공선택", "교선1균형" → "교양선택 1균형".
///
/// 정확한 이름을 확인하지 못한 "전기", "일선"과 그 밖의 글자는 그대로 둔다.
String courseTypeName(String courseType) {
  final type = courseType.trim();
  const names = {'전필': '전공필수', '전선': '전공선택', '교필': '교양필수', '교선': '교양선택'};
  final match = RegExp(r'^(전필|전선|교필|교선)(\d.*)?$').firstMatch(type);
  if (match == null) return type;
  final rest = match.group(2);
  return '${names[match.group(1)]}${rest == null ? '' : ' $rest'}';
}
