import 'dart:typed_data';

import 'package:daejin_app/screens/notice/models/notice_item.dart';
import 'package:daejin_app/screens/notice/services/notice_read_storage.dart';
import 'package:daejin_app/services/notice_background.dart';
import 'package:daejin_app/services/notice_service.dart';
import 'package:daejin_app/services/notice_watcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

NoticeItem _n(
  String title, {
  NoticeTag tag = NoticeTag.academic,
  bool isNew = false,
}) => NoticeItem(
  title: title,
  author: '학사팀',
  date: '2026.10.31',
  viewCount: 0,
  tag: tag,
  isNew: isNew,
);

class _FakeNotices implements NoticeServiceBase {
  List<NoticeItem> academic = [_n('학사 1'), _n('학사 2')];
  List<NoticeItem> mileage = [_n('마일리지 1', tag: NoticeTag.mileage)];
  List<NoticeItem> general = [_n('일반 1', tag: NoticeTag.general)];
  List<NoticeItem> scholarship = [_n('장학 1', tag: NoticeTag.scholarship)];
  bool failGeneral = false;

  @override
  Future<List<NoticeItem>> fetchNotices(
    NoticeBoard board, {
    bool forceRefresh = false,
  }) async {
    if (board == NoticeBoard.academic) return academic;
    if (board == NoticeBoard.general) {
      if (failGeneral) throw const NoticeException('fail');
      return general;
    }
    if (board == NoticeBoard.scholarship) return scholarship;
    return mileage;
  }

  @override
  Future<NoticeDetail> fetchDetail(String detailPath) =>
      throw UnimplementedError();

  @override
  Future<Uint8List> downloadAttachment(String url) =>
      throw UnimplementedError();
}

/// OS에 등록/취소한 기록만 남기는 가짜 백그라운드 작업.
class _FakeBackground implements NoticeBackground {
  final calls = <String>[];

  @override
  Future<void> start() async => calls.add('start');

  @override
  Future<void> stop() async => calls.add('stop');
}

void main() {
  late _FakeNotices service;
  late _FakeBackground background;
  late List<String> alerts;
  late NoticeWatcher watcher;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    service = _FakeNotices();
    background = _FakeBackground();
    alerts = [];
    watcher = NoticeWatcher(
      service: service,
      prefs: SharedPreferencesAsync(),
      background: background,
      alert: ({required id, required title, required body}) async =>
          alerts.add('$title|$body'),
    );
  });

  test('처음 확인할 때는 지금 공지를 모두 본 것으로 두고 알리지 않는다', () async {
    await watcher.setEnabled(true);
    expect(await watcher.check(), isEmpty);
    expect(alerts, isEmpty);
    expect(await watcher.hasPending(), isFalse);
  });

  test('다음 확인에서 처음 보는 공지만 새 공지로 잡고 점을 켠다', () async {
    await watcher.check();
    service.academic = [_n('학사 3'), ...service.academic];

    final fresh = await watcher.check();
    expect(fresh.map((n) => n.title), ['학사 3']);
    expect(await watcher.hasPending(), isTrue);
    expect(alerts, isEmpty, reason: '알림은 기본 꺼짐');

    expect(await watcher.check(), isEmpty, reason: '같은 공지는 한 번만');
  });

  test('알림을 켜 두면 새 공지마다 알리고, 3개를 넘으면 한 번으로 묶는다', () async {
    await watcher.setEnabled(true);
    await watcher.check();

    service.academic = [_n('학사 3'), ...service.academic];
    await watcher.check();
    expect(alerts, ['새 공지가 올라왔어요|학사 3']);

    alerts.clear();
    service.academic = [
      for (var i = 4; i <= 7; i++) _n('학사 $i'),
      ...service.academic,
    ];
    await watcher.check();
    expect(alerts, ['새 공지가 4개 올라왔어요|학사 4']);
  });

  test('처음 확인 때 게시판 하나가 실패하면 기록을 남기지 않는다', () async {
    await watcher.setEnabled(true);
    service.failGeneral = true;
    await watcher.check();

    service.failGeneral = false;
    expect(await watcher.check(), isEmpty, reason: '이때가 처음 기록');
    expect(alerts, isEmpty);
  });

  test('새 공지가 수백 개 쌓여도 계속 고정된 공지를 다시 알리지 않는다', () async {
    final pinned = _n('고정 공지');
    service.academic = [pinned];
    await watcher.check();
    await watcher.setEnabled(true);
    for (var i = 0; i < 110; i++) {
      service.academic = [pinned, for (var k = 0; k < 3; k++) _n('새 글 $i-$k')];
      await watcher.check();
    }
    expect(alerts.where((a) => a.contains('고정 공지')), isEmpty);
  });

  test('clearPending으로 점을 끈다', () async {
    await watcher.check();
    service.academic = [_n('학사 3'), ...service.academic];
    await watcher.check();
    await watcher.clearPending();
    expect(await watcher.hasPending(), isFalse);
  });

  test('알림을 켜면 백그라운드 확인을 등록하고, 끄면 취소한다', () async {
    await watcher.setEnabled(true);
    await watcher.setEnabled(false);
    expect(background.calls, ['start', 'stop']);
    expect(await watcher.isEnabled(), isFalse);
  });

  test('앱 시작 시 알림이 켜져 있을 때만 백그라운드 확인을 다시 등록한다', () async {
    await watcher.restoreBackground();
    expect(background.calls, isEmpty);

    await watcher.setEnabled(true);
    background.calls.clear();
    await watcher.restoreBackground();
    expect(background.calls, ['start']);
  });

  group('hasUnread (공지사항 화면의 "새 글"과 같은 기준)', () {
    test('처음 켰을 때도 게시판 새 글 표시가 있고 안 읽었으면 true', () async {
      service.academic = [_n('새 학사공지', isNew: true), _n('예전 공지')];
      await watcher.check(); // 처음 기록이라 hasPending은 false
      expect(await watcher.hasPending(), isFalse);
      expect(await watcher.hasUnread(), isTrue);
    });

    test('새 글을 모두 읽으면 false', () async {
      final fresh = _n('새 학사공지', isNew: true);
      service.academic = [fresh];
      await NoticeReadStorage(prefs: SharedPreferencesAsync())
          .save({fresh.key});
      expect(await watcher.hasUnread(), isFalse);
    });

    test('새 글 표시가 없으면 false', () async {
      expect(await watcher.hasUnread(), isFalse);
    });

    test('한 게시판이 실패해도 다른 게시판의 새 글은 찾는다', () async {
      service.failGeneral = true;
      service.academic = [_n('새 학사공지', isNew: true)];
      expect(await watcher.hasUnread(), isTrue);
    });
  });

  test('업데이트로 늘어난 게시판의 기존 공지는 새 공지로 알리지 않는다', () async {
    // 게시판 기록이 생기기 전(학사·마일리지만 확인하던 때)의 저장 상태.
    final prefs = SharedPreferencesAsync();
    await prefs.setStringList('notice_watch_seen', [
      for (final n in [...service.academic, ...service.mileage]) n.key,
    ]);
    await watcher.setEnabled(true);

    expect(await watcher.check(), isEmpty);
    expect(alerts, isEmpty);
    expect(await watcher.hasPending(), isFalse);

    // 그다음부터는 새 게시판의 새 글도 알린다.
    service.general = [_n('일반 2', tag: NoticeTag.general), ...service.general];
    await watcher.check();
    expect(alerts, ['새 공지가 올라왔어요|일반 2']);
  });

  test('여러 게시판에 같은 글이 올라와도 알림은 한 번만 보낸다', () async {
    await watcher.setEnabled(true);
    await watcher.check();

    final shared = _n('장학 계좌 입력 안내', tag: NoticeTag.general);
    service.general = [shared, ...service.general];
    service.scholarship = [
      _n('장학 계좌 입력 안내', tag: NoticeTag.scholarship),
      ...service.scholarship,
    ];
    await watcher.check();
    expect(alerts, ['새 공지가 올라왔어요|장학 계좌 입력 안내']);
  });
}
