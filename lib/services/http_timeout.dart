import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// [request]를 보내고 본문까지 다 받아 돌려준다. 응답이 오지 않거나, 받는 도중
/// [limit] 동안 아무것도 오지 않으면 `TimeoutException`을 던지고 연결을 끊는다.
///
/// `client.send(request).timeout(...)`은 응답 머리만 기다리므로, 서버가 본문을
/// 보내다 멈추면 끝없이 기다리게 된다. 느려도 조금씩 오고 있으면 끊지 않는다.
Future<http.Response> sendWithTimeout(
  http.Client client,
  http.BaseRequest request, {
  Duration limit = const Duration(seconds: 15),
}) async {
  final response = await client.send(request).timeout(limit);
  return http.Response.bytes(
    await _readBody(response.stream, limit),
    response.statusCode,
    request: response.request,
    headers: response.headers,
    isRedirect: response.isRedirect,
    persistentConnection: response.persistentConnection,
    reasonPhrase: response.reasonPhrase,
  );
}

Future<Uint8List> _readBody(Stream<List<int>> stream, Duration limit) {
  final body = BytesBuilder(copy: false);
  final result = Completer<Uint8List>();
  late final StreamSubscription<List<int>> subscription;
  Timer? timer;
  void restartTimer() {
    timer?.cancel();
    timer = Timer(limit, () {
      subscription.cancel().ignore();
      result.completeError(TimeoutException('응답이 중간에 멈췄어요', limit));
    });
  }

  restartTimer();
  subscription = stream.listen(
    (chunk) {
      body.add(chunk);
      restartTimer();
    },
    onError: (Object e, StackTrace stack) {
      timer?.cancel();
      result.completeError(e, stack);
    },
    onDone: () {
      timer?.cancel();
      result.complete(body.takeBytes());
    },
    cancelOnError: true,
  );
  return result.future;
}
