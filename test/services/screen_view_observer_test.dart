import 'dart:io';

import 'package:daejin_app/services/screen_view_observer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Route<void> _page(String name) => MaterialPageRoute(
  settings: RouteSettings(name: name),
  builder: (_) => Scaffold(body: Text(name)),
);

void main() {
  test('모든 화면에 통계 이름이 붙어 있다', () {
    final missing = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final code = file.readAsStringSync();
      for (final m in RegExp(
        r'(Material|Cupertino)PageRoute(<[^(]*>)?\((?!\s*settings:)',
      ).allMatches(code)) {
        final line = '\n'.allMatches(code.substring(0, m.start)).length + 1;
        missing.add('${file.path}:$line');
      }
    }
    expect(missing, isEmpty);
  });

  testWidgets('화면을 열고 돌아올 때 이름을 알리고, 첫 화면과 팝업은 세지 않는다', (tester) async {
    final names = <String>[];
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        navigatorObservers: [ScreenViewObserver(names.add)],
        home: const Text('첫 화면'),
      ),
    );
    expect(names, isEmpty);

    key.currentState!.pushReplacement(_page('홈'));
    await tester.pumpAndSettle();
    key.currentState!.push(_page('학식'));
    await tester.pumpAndSettle();
    showDialog<void>(
      context: key.currentContext!,
      builder: (_) => const AlertDialog(),
      useRootNavigator: false,
    ).ignore();
    await tester.pumpAndSettle();
    key.currentState!.pop();
    await tester.pumpAndSettle();
    expect(names, ['홈', '학식']);

    key.currentState!.pop();
    await tester.pumpAndSettle();
    expect(names, ['홈', '학식', '홈']);
  });

  testWidgets('여러 화면을 한꺼번에 닫으면 스쳐 간 화면은 세지 않는다', (tester) async {
    final names = <String>[];
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        navigatorObservers: [ScreenViewObserver(names.add)],
        home: const Text('첫 화면'),
      ),
    );
    final navigator = key.currentState!;
    navigator.pushReplacement(_page('홈'));
    await tester.pumpAndSettle();
    for (final name in ['모아보기', '날씨']) {
      navigator.push(_page(name));
      await tester.pumpAndSettle();
    }
    names.clear();
    navigator.popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();
    expect(names, ['홈']);

    // 하단 탭으로 다른 탭에 갈 때.
    navigator.push(_page('모아보기'));
    await tester.pumpAndSettle();
    names.clear();
    navigator.pushAndRemoveUntil(_page('캘린더'), (route) => route.isFirst);
    await tester.pumpAndSettle();
    expect(names, ['캘린더']);
  });
}
