import 'package:flutter/foundation.dart';

import '../../../services/notice_service.dart';
import '../../notice/models/notice_item.dart';

/// 홈 위쪽 공지 칸에 보여 줄 공지는 최근 것부터 이만큼.
const int _maxNotices = 3;

/// 로그인 없이 볼 수 있는 게시판의 최근 공지. 다가오는 학사일정은 홈의 작은 칸에
/// 이미 나와 넣지 않는다.
///
/// 공지 서비스는 받은 목록을 기기에 1시간 저장해 두고 그 안에는 학교에 다시 묻지
/// 않는다. 홈은 새 공지 확인이 끝난 뒤 이 함수를 불러서 보통 저장분을 쓴다.
Future<List<NoticeItem>> loadHomeNotices(NoticeServiceBase service) async {
  final items = <NoticeItem>[];
  // 새 공지 확인([NoticeWatcher.check])과 같은 게시판을 읽어야 저장분을 같이 쓴다.
  for (final board in NoticeBoard.values) {
    if (board.requiresLogin || !board.listed) continue;
    try {
      items.addAll(await service.fetchNotices(board));
    } catch (e) {
      debugPrint('[HomeNotice] ${board.name} 공지 읽기 실패: $e');
    }
  }
  // 날짜는 "2026.11.06" 형식이라 글자 순서가 곧 날짜 순서다.
  items.sort((a, b) => b.date.compareTo(a.date));
  return items.take(_maxNotices).toList();
}
