import 'package:daejin_app/utils/batched.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('세 개씩만 동시에 실행하고 순서대로 돌려준다', () async {
    var running = 0;
    var peak = 0;
    final result = await runBatched([
      for (var i = 0; i < 8; i++)
        () async {
          running++;
          if (running > peak) peak = running;
          await Future<void>.delayed(Duration(milliseconds: 8 - i));
          running--;
          return i;
        },
    ]);
    expect(result, [0, 1, 2, 3, 4, 5, 6, 7]);
    expect(peak, 3);
  });

  test('실패하면 남은 것은 시작하지 않는다', () async {
    var started = 0;
    await expectLater(
      runBatched([
        for (var i = 0; i < 9; i++)
          () async {
            started++;
            if (i == 1) throw StateError('끊김');
          },
      ]),
      throwsStateError,
    );
    expect(started, 3);
  });
}
