// 약관·개인정보 처리방침이 앱의 실제 동작과 다시 어긋나지 않는지 확인한다.
import 'package:daejin_app/screens/terms_detail_screen.dart';
import 'package:flutter/material.dart';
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

  testWidgets('MY에서 연 이용약관 위쪽에서 처리방침 전문을 열고 돌아온다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: TermsDetailScreen(
          title: '이용약관',
          body: terms,
          showPrivacyLink: true,
        ),
      ),
    );

    // 스크롤하지 않아도 보이는 위쪽에 있다.
    final link = find.text('개인정보 처리방침 보기');
    expect(tester.getBottomLeft(link).dy, lessThan(568 / 2));
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.text('개인정보 처리방침'), findsOneWidget);
    expect(find.text('제1조 (개인정보의 처리 목적)'), findsOneWidget);
    expect(link, findsNothing); // 처리방침 화면에는 같은 줄이 또 나오지 않는다.

    await tester.tap(find.bySemanticsLabel('뒤로'));
    await tester.pumpAndSettle();
    expect(find.text('이용약관'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('약관 동의 화면에서 여는 이용약관에는 처리방침 줄이 없다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TermsDetailScreen(title: '이용약관', body: terms),
      ),
    );
    expect(find.text('개인정보 처리방침 보기'), findsNothing);
  });

  test('처리방침에 적힌 보는 방법이 실제 메뉴와 같다', () {
    expect(policy, contains('MY → 이용약관 → 개인정보 처리방침 보기'));
    expect(policy, isNot(contains('MY → 개인정보 처리방침')));
  });
}
