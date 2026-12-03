import '../../notice/models/notice_item.dart';
import '../models/calendar_event.dart';

/// 학사공지 제목 검색 하나(낱말 → 그 낱말이 제목에 든 글).
typedef NoticeTitleSearch = Future<List<NoticeItem>> Function(String word);

/// 검색에 쓰지 않는 흔한 낱말. 이것만으로 찾으면 상관없는 글이 너무 많이 걸린다.
const _commonWords = {'및', '안내', '기간', '신청', '확인', '이수', '발급'};

/// 한 번에 보내는 검색 수의 최대값.
const _maxSearches = 3;

/// 공지를 일정 시작 며칠 전까지 거슬러 찾는지. 학교는 보통 한두 달 전에 안내를
/// 올린다(예: 겨울 계절학기 12/21 시작 → 10/16·11/05·11/30 공지).
const relatedNoticeDaysBefore = 90;

/// 일정 제목을 검색 낱말로 나눈다. 괄호 속, "2026학년도"·"2학기", 한 글자 낱말,
/// 흔한 낱말은 뺀다. 예: "성적 확인 및 이의신청" → [성적, 이의신청].
List<String> relatedNoticeWords(String title) {
  final cleaned = title
      .replaceAll(RegExp(r'\([^)]*\)'), ' ')
      .replaceAll(RegExp(r'\d{4}학년도|\d학기'), ' ');
  return <String>{
    for (final w in cleaned.split(RegExp(r'\s+')))
      if (w.length >= 2 && !_commonWords.contains(w)) w,
  }.toList();
}

/// [event]와 관련된 학사공지. 학사일정엔 원문 주소가 없어서 제목 낱말로 찾는다
/// (사용자 결정, 2026-12-03).
///
/// 낱말마다 검색해 합치고, 일정 시작 [relatedNoticeDaysBefore]일 전부터 끝나는
/// 날까지 올라온 글만 남긴다(작년 같은 글을 빼려고). 그중 제목에 일정 낱말이
/// 가장 많이 든 글만, 최근 글 순으로 최대 [limit]건. 검색이 모두 실패하면 첫 오류를 던진다.
Future<List<NoticeItem>> findRelatedNotices({
  required CalendarEvent event,
  required NoticeTitleSearch search,
  int limit = 5,
}) async {
  final words = relatedNoticeWords(event.title).take(_maxSearches).toList();
  if (words.isEmpty) return const [];

  Object? firstError;
  Future<List<NoticeItem>> safeSearch(String word) async {
    try {
      return await search(word);
    } catch (e) {
      firstError ??= e;
      return const [];
    }
  }

  final results = await Future.wait(words.map(safeSearch));
  if (firstError != null && results.every((r) => r.isEmpty)) {
    throw firstError!;
  }

  final from = DateTime(
    event.startDate.year,
    event.startDate.month,
    event.startDate.day - relatedNoticeDaysBefore,
  );
  final to = DateTime(
    event.endDate.year,
    event.endDate.month,
    event.endDate.day,
  );
  final byKey = <String, NoticeItem>{};
  for (final n in results.expand((r) => r)) {
    final date = _parseDate(n.date);
    if (date == null || date.isBefore(from) || date.isAfter(to)) continue;
    byKey[n.detailPath ?? n.key] = n;
  }

  int matched(NoticeItem n) {
    final title = n.title.replaceAll(' ', '');
    return words.where((w) => title.contains(w)).length;
  }

  final notices = byKey.values.toList()
    ..sort((a, b) {
      final byMatch = matched(b).compareTo(matched(a));
      if (byMatch != 0) return byMatch;
      return b.date.compareTo(a.date); // "2026.11.30" 꼴이라 글자 비교로 충분
    });
  // 낱말이 가장 많이 든 글만 남긴다. 예: "기말 수업평가"로 찾으면 "기말"만 든
  // 기말시험 공지는 빼고 "기말 수업평가 시행 안내"만 보여 준다.
  if (notices.isEmpty) return const [];
  final best = matched(notices.first);
  return notices.where((n) => matched(n) == best).take(limit).toList();
}

/// "2026.11.30" → 날짜. 꼴이 다르면 null.
DateTime? _parseDate(String s) {
  final m = RegExp(r'^(\d{4})\.(\d{2})\.(\d{2})$').firstMatch(s.trim());
  if (m == null) return null;
  return DateTime(
    int.parse(m.group(1)!),
    int.parse(m.group(2)!),
    int.parse(m.group(3)!),
  );
}
