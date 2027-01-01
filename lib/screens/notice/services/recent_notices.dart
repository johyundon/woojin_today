import 'package:flutter/foundation.dart';

import '../../../services/notice_service.dart';
import '../models/notice_item.dart';

/// 로그인 없이 볼 수 있는 게시판(학사·마일리지장학)의 공지를 최근 것부터 모은다.
/// 못 받은 게시판은 건너뛰고, 하나도 못 받았으면 그 오류를 던진다([orThrow]일 때).
Future<List<NoticeItem>> loadRecentNotices(
  NoticeServiceBase notices, {
  bool orThrow = false,
}) async {
  final items = <NoticeItem>[];
  Object? error;
  // 새 공지 확인([NoticeWatcher.check])과 같은 게시판을 읽어야 저장분을 같이 쓴다.
  for (final board in NoticeBoard.values) {
    if (board.requiresLogin || !board.listed) continue;
    try {
      items.addAll(await notices.fetchNotices(board));
    } catch (e) {
      debugPrint('[Notice] ${board.name} 공지 읽기 실패: $e');
      error = e;
    }
  }
  if (orThrow && items.isEmpty && error != null) throw error;
  // 날짜는 "2026.11.06" 형식이라 글자 순서가 곧 날짜 순서다.
  items.sort((a, b) => b.date.compareTo(a.date));
  return items;
}
