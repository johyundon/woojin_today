// 자료 출처의 글자를 누르면 그 출처의 주소가 열리는지 확인한다.
import 'package:daejin_app/widgets/data_credit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('누른 출처의 주소를 열고, 좁은 폭에서도 넘치지 않는다', (tester) async {
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 200,
            child: DataCredit(
              links: const [
                ('자료 출처', 'https://example.com/source'),
                ('라이선스', 'https://example.com/license'),
              ],
              note: '앱에 맞게 바꿔 표시했어요',
              openLink: (_, url) async => opened.add(url),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('라이선스'));
    await tester.tap(find.text('자료 출처'));
    expect(opened, [
      'https://example.com/license',
      'https://example.com/source',
    ]);
    expect(find.text('앱에 맞게 바꿔 표시했어요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
