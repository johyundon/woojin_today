import 'package:flutter/widgets.dart';

/// [route]를 띄우고, 그 화면이 닫히는 움직임까지 다 끝난 뒤 결과를 돌려준다.
///
/// 보통 `push`는 닫히기 시작하자마자 결과를 준다. 그 순간 카카오 지도를
/// 옮기면 지도가 조금 가다 멈춰서, 검색한 건물로 가지 않았다(2026-12-10).
Future<T?> pushUntilClosed<T>(
  NavigatorState navigator,
  TransitionRoute<T> route,
) async {
  final result = await navigator.push(route);
  await route.completed;
  return result;
}
