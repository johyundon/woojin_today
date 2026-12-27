// 서버가 응답을 보내다 멈춰도 끝없이 기다리지 않는지 확인한다.
import 'dart:async';
import 'dart:convert';

import 'package:daejin_app/services/http_timeout.dart';
import 'package:daejin_app/services/notice_service.dart';
import 'package:daejin_app/services/portal_login_service.dart';
import 'package:daejin_app/services/twin_client.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 머리와 본문 일부만 보내고 멈추는 서버.
http.Client _stalling({void Function()? onCancel}) =>
    MockClient.streaming((_, _) async {
      final body = StreamController<List<int>>(onCancel: onCancel)
        ..add(utf8.encode('<html>'));
      return http.StreamedResponse(body.stream, 200);
    });

/// [call]이 1분 안에 던진 오류. 아직도 기다리고 있으면 null.
Future<Object?> _errorWithinMinute(Future<Object?> Function() call) async {
  Object? error;
  final async = FakeAsync();
  async.run((_) {
    call().then<void>((_) {}, onError: (Object e) => error = e);
  });
  async.elapse(const Duration(minutes: 1));
  return error;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('본문이 멈추면 시간 초과로 끝내고 연결을 끊는다', () async {
    var cancelled = false;
    final client = _stalling(onCancel: () => cancelled = true);
    final error = await _errorWithinMinute(
      () => sendWithTimeout(client, http.Request('GET', Uri.https('a.test'))),
    );
    expect(error, isA<TimeoutException>());
    expect(cancelled, isTrue);
  });

  test('느려도 조금씩 오고 있으면 끝까지 받는다', () async {
    final client = MockClient.streaming(
      (_, _) async => http.StreamedResponse(
        Stream.periodic(
          const Duration(milliseconds: 200),
          (i) => utf8.encode('$i'),
        ).take(4),
        200,
      ),
    );
    // 전체(0.8초)는 제한(0.5초)보다 길지만 한 번도 0.5초 넘게 쉬지 않는다.
    final response = await sendWithTimeout(
      client,
      http.Request('GET', Uri.https('a.test')),
      limit: const Duration(milliseconds: 500),
    );
    expect(response.body, '0123');
  });

  test('로그인·공지·T-WIN 모두 응답이 멈추면 네트워크 오류로 끝난다', () async {
    expect(
      await _errorWithinMinute(
        () =>
            PortalLoginService(clientFactory: _stalling)
                .login(userId: '1', userPwd: 'p'),
      ),
      isA<PortalLoginException>(),
    );
    expect(
      await _errorWithinMinute(
        () =>
            NoticeService(client: _stalling())
                .fetchNotices(NoticeBoard.academic),
      ),
      isA<NoticeException>().having((e) => e.isNetwork, 'isNetwork', isTrue),
    );
    expect(
      await _errorWithinMinute(
        () =>
            TwinClient(_stalling())
                .send(http.Request('GET', Uri.https('together.daejin.ac.kr'))),
      ),
      isA<TwinException>().having(
        (e) => e.failure,
        'failure',
        TwinFailure.network,
      ),
    );
  });
}
