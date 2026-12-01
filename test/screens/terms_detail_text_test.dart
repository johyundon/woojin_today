// 약관·개인정보 처리방침이 앱의 실제 동작과 다시 어긋나지 않는지 확인한다.
import 'package:daejin_app/screens/terms_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const terms = TermsDetailScreen.termsOfServiceBody;
  const policy = TermsDetailScreen.privacyPolicyBody;

  test('앱에 없는 광고·블루투스 얘기가 없다', () {
    for (final text in [terms, policy]) {
      expect(text, isNot(contains('AdMob')));
      expect(text, isNot(contains('BLUETOOTH')));
    }
  });

  test('실제로 쓰는 외부 서비스와 위치 사용을 처리방침에 적는다', () {
    for (final word in ['Firebase Analytics', 'Kakao', 'Open-Meteo', '현재 위치']) {
      expect(policy, contains(word));
    }
  });

  test('조 번호가 1부터 빠짐없이 이어진다', () {
    for (final text in [terms, policy]) {
      final numbers = RegExp(
        r'^제(\d+)조 \(',
        multiLine: true,
      ).allMatches(text).map((m) => int.parse(m.group(1)!)).toList();
      expect(numbers, List.generate(numbers.length, (i) => i + 1));
      expect(numbers, isNotEmpty);
    }
  });
}
