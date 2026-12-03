import 'package:daejin_app/screens/campus_map/services/map_tap_gate.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('한 번 누르면 0.2초 뒤에 처리한다', () {
    fakeAsync((async) {
      final gate = MapTapGate();
      var handled = 0;
      gate.tap(() => handled++);
      async.elapse(const Duration(milliseconds: 199));
      expect(handled, 0);
      async.elapse(const Duration(milliseconds: 1));
      expect(handled, 1);
    });
  });

  test('0.2초 안에 두 번 오면(손가락 두 개) 둘 다 버린다', () {
    fakeAsync((async) {
      final gate = MapTapGate();
      var handled = 0;
      gate.tap(() => handled++);
      async.elapse(const Duration(milliseconds: 50));
      gate.tap(() => handled++);
      async.elapse(const Duration(seconds: 1));
      expect(handled, 0);
    });
  });

  test('누른 뒤 지도가 움직이면 처리하지 않는다', () {
    fakeAsync((async) {
      final gate = MapTapGate();
      var handled = 0;
      gate.tap(() => handled++);
      async.elapse(const Duration(milliseconds: 100));
      gate.suppress();
      async.elapse(const Duration(seconds: 1));
      expect(handled, 0);
    });
  });

  test('지도가 멈춘 직후 0.3초 안의 신호는 버리고, 그 뒤엔 처리한다', () {
    fakeAsync((async) {
      final gate = MapTapGate();
      var handled = 0;
      gate.suppress();
      async.elapse(const Duration(milliseconds: 250));
      gate.tap(() => handled++);
      async.elapse(const Duration(seconds: 1));
      expect(handled, 0);
      gate.tap(() => handled++);
      async.elapse(const Duration(seconds: 1));
      expect(handled, 1);
    });
  });
}
