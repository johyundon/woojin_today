/// [tasks]를 한 번에 [size]개씩만 실행하고 결과를 순서대로 돌려준다.
///
/// 여러 페이지를 한꺼번에 요청하면(학과 인원이 많으면 20쪽이 넘는다) 학교 서버에
/// 몰리므로 나눠 보낸다. 하나라도 실패하면 남은 것은 시작하지 않고 그 오류를
/// 던진다.
Future<List<T>> runBatched<T>(
  List<Future<T> Function()> tasks, {
  int size = 3,
}) async {
  final results = <T>[];
  for (var i = 0; i < tasks.length; i += size) {
    results.addAll(
      await Future.wait([for (final task in tasks.skip(i).take(size)) task()]),
    );
  }
  return results;
}
