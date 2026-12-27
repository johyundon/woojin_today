/// [name] 뒤에 붙일 "로/으로". 받침이 없거나 ㄹ 받침이면 "로", 그 밖의 받침이면
/// "으로"다. 숫자는 읽는 소리로 정한다(0·3·6: 영·삼·육 → "으로"). 끝의 닫는
/// 괄호는 건너뛴다("학과(야)" → "야"). 한글도 숫자도 아니면 "(으)로".
String directionParticle(String name) {
  final text = name.replaceFirst(RegExp(r'[)\s]+$'), '');
  if (text.isEmpty) return '(으)로';
  final last = text[text.length - 1];
  if ('036'.contains(last)) return '으로';
  if ('12456789'.contains(last)) return '로';
  final code = last.codeUnitAt(0);
  if (code < 0xAC00 || code > 0xD7A3) return '(으)로';
  final finalConsonant = (code - 0xAC00) % 28;
  const rieul = 8;
  return finalConsonant == 0 || finalConsonant == rieul ? '로' : '으로';
}
