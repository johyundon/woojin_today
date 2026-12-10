import 'package:daejin_app/utils/push_until_closed.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 2026-12-10: 지도 검색 화면이 닫히는 도중에 지도를 옮겨, 체육관을 검색해도
  // 지도가 예술관에 머물렀다. 결과는 화면이 다 닫힌 뒤에야 받아야 한다.
  testWidgets('위 화면이 다 닫힌 뒤에야 결과를 돌려준다', (tester) async {
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navKey, home: const SizedBox()),
    );

    String? result;
    var done = false;
    pushUntilClosed<String>(
      navKey.currentState!,
      MaterialPageRoute(builder: (_) => const Scaffold()),
    ).then((value) {
      result = value;
      done = true;
    });
    await tester.pumpAndSettle();

    navKey.currentState!.pop('체육관');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(done, isFalse, reason: '닫히는 중에는 아직 끝나지 않아야 한다');

    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect(result, '체육관');
  });
}
