import 'dart:async';

/// 지도를 누른 신호를 바로 처리하지 않고 잠깐 기다렸다가 처리하는 장치.
///
/// 새 지도(kakao_map_sdk)는 두 손가락으로 지도를 돌릴 때 "지도를 눌렀다"는
/// 신호를 함께 보내는 일이 있다(시뮬레이터에서 4번 중 1번, 본관·체육관이
/// 눌린 것으로 처리됨). 그래서 이렇게 걸러 낸다.
/// - 누른 신호가 오면 [delay] 뒤에 처리한다.
/// - 그 사이 지도가 움직이거나 핀이 눌리면([suppress]) 처리하지 않는다.
/// - 그 사이 누른 신호가 또 오면(손가락 두 개, 두 번 톡톡) 둘 다 버린다.
/// - [suppress] 뒤 [quietPeriod] 안에 온 신호도 버린다.
class MapTapGate {
  MapTapGate({
    this.delay = const Duration(milliseconds: 200),
    this.quietPeriod = const Duration(milliseconds: 300),
  });

  final Duration delay;
  final Duration quietPeriod;

  Timer? _pending;
  Timer? _quiet;

  /// 지도를 누른 신호. 걸러지지 않으면 [delay] 뒤에 [handle]을 부른다.
  void tap(void Function() handle) {
    if (_quiet?.isActive ?? false) return;
    if (_pending?.isActive ?? false) {
      _pending!.cancel();
      return;
    }
    _pending = Timer(delay, handle);
  }

  /// 지도가 움직이기 시작했거나 멈췄을 때, 핀이 눌렸을 때 부른다.
  void suppress() {
    _pending?.cancel();
    _quiet?.cancel();
    _quiet = Timer(quietPeriod, () {});
  }

  void dispose() {
    _pending?.cancel();
    _quiet?.cancel();
  }
}
