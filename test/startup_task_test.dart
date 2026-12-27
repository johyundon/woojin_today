import 'dart:async';

import 'package:daejin_app/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('준비가 실패하거나 끝나지 않아도 앱은 계속 켜진다', () async {
    await runStartupTask('실패', () async => throw StateError('초기화 실패'));
    await runStartupTask(
      '멈춤',
      () => Completer<void>().future,
      limit: const Duration(milliseconds: 20),
    );
  });
}
