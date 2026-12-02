import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:daejin_app/services/session_cache.dart';
import 'package:daejin_app/services/student_info_service.dart';

/// 호출 횟수를 세고, 응답 시점을 테스트가 정하는 가짜 서비스.
class _CountingStudentInfo implements StudentInfoServiceBase {
  int calls = 0;
  Completer<StudentInfoResponse> next = Completer();

  @override
  Future<StudentInfoResponse> fetchStudentInfo({required String userId2}) {
    calls++;
    return next.future;
  }
}

void main() {
  setUp(SessionCache.clear);

  test('같은 요청이 진행 중이면 새로 보내지 않고 그 결과를 함께 받는다', () async {
    final service = _CountingStudentInfo();
    final first = SessionCache.getStudentInfo(service, userId2: 'u');
    final second = SessionCache.getStudentInfo(service, userId2: 'u');
    expect(service.calls, 1);

    const response = StudentInfoResponse(name: '테스트학생');
    service.next.complete(response);
    expect(await first, same(response));
    expect(await second, same(response));

    // 끝난 뒤에는 저장된 결과를 쓴다.
    expect(await SessionCache.getStudentInfo(service, userId2: 'u'), response);
    expect(service.calls, 1);
  });

  test('실패한 요청은 함께 기다린 쪽에도 실패로 가고, 다음 호출은 다시 보낸다', () async {
    final service = _CountingStudentInfo();
    final first = SessionCache.getStudentInfo(service, userId2: 'u');
    final second = SessionCache.getStudentInfo(service, userId2: 'u');
    service.next.completeError(Exception('네트워크 오류'));
    await expectLater(first, throwsException);
    await expectLater(second, throwsException);

    service.next = Completer()
      ..complete(const StudentInfoResponse(name: '테스트학생'));
    final retry = await SessionCache.getStudentInfo(service, userId2: 'u');
    expect(retry.name, '테스트학생');
    expect(service.calls, 2);
  });

  test('forceRefresh는 진행 중인 요청에 끼지 않고 새로 보낸다', () async {
    final service = _CountingStudentInfo();
    final first = SessionCache.getStudentInfo(service, userId2: 'u');
    final forced = SessionCache.getStudentInfo(
      service,
      userId2: 'u',
      forceRefresh: true,
    );
    expect(service.calls, 2);
    service.next.complete(const StudentInfoResponse());
    await first;
    await forced;
  });
}
