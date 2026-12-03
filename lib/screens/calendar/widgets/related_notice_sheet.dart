import 'package:flutter/material.dart';

import '../../../services/notice_service.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/pressable.dart';
import '../../notice/models/notice_item.dart';
import '../../notice/services/notice_read_storage.dart';
import '../../notice/widgets/notice_list_card.dart';
import '../models/calendar_event.dart';
import '../services/related_notice_finder.dart';
import 'calendar_colors.dart';
import 'sheet_header.dart';

/// 학사일정 상세의 "관련 공지 보기"를 누르면 올라오는 창. 학사공지에서 일정 제목
/// 낱말로 찾은 글을 보여 주고, 누르면 공지 상세 화면으로 간다.
/// [search]는 제목 검색([NoticeService.searchAcademicTitles]), [detailService]는
/// 공지 상세를 받을 서비스다.
Future<void> showRelatedNoticeSheet(
  BuildContext context, {
  required CalendarEvent event,
  required NoticeTitleSearch search,
  required NoticeServiceBase detailService,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: CalendarColors.barrier,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (_) => _RelatedNoticeBody(
      event: event,
      search: search,
      detailService: detailService,
    ),
  );
}

class _RelatedNoticeBody extends StatefulWidget {
  const _RelatedNoticeBody({
    required this.event,
    required this.search,
    required this.detailService,
  });

  final CalendarEvent event;
  final NoticeTitleSearch search;
  final NoticeServiceBase detailService;

  @override
  State<_RelatedNoticeBody> createState() => _RelatedNoticeBodyState();
}

class _RelatedNoticeBodyState extends State<_RelatedNoticeBody> {
  late Future<List<NoticeItem>> _future = _load();

  /// 공지사항 화면처럼 이 창이 열려 있는 동안만 기억한다.
  final Set<String> _bookmarked = {};

  Future<List<NoticeItem>> _load() =>
      findRelatedNotices(event: widget.event, search: widget.search);

  /// 공지사항 화면과 같은 "읽음" 저장소에 남긴다. 글을 열 때만 만든다.
  Future<void> _markRead(NoticeItem notice) async {
    final storage = NoticeReadStorage();
    final read = await storage.load();
    if (read.add(notice.key)) await storage.save(read);
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.8;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 38),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(child: SheetGrabber()),
            const SizedBox(height: 22),
            const Text(
              '관련 공지',
              style: TextStyle(
                color: AppColors.textStrong,
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.63,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              "학사공지에서 찾은 '${widget.event.title}' 관련 글이에요",
              style: const TextStyle(
                color: AppColors.textSub,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            Flexible(
              child: FutureBuilder<List<NoticeItem>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 36),
                      child: Center(
                        child: CircularProgressIndicator(color: AppColors.blue),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return _Message(
                      text: '공지를 불러오지 못했어요',
                      actionLabel: '다시 시도',
                      onAction: () => setState(() {
                        _future = _load();
                      }),
                    );
                  }
                  final notices = snapshot.data ?? const [];
                  if (notices.isEmpty) {
                    return const _Message(text: '아직 이 일정과 관련된 공지가 없어요');
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 4),
                    itemCount: notices.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final n = notices[i];
                      return NoticeListCard(
                        notice: n,
                        bookmarked: _bookmarked.contains(n.key),
                        unread: false,
                        onBookmarkTap: () => setState(() {
                          if (!_bookmarked.remove(n.key)) {
                            _bookmarked.add(n.key);
                          }
                        }),
                        onOpened: () => _markRead(n),
                        detailService: widget.detailService,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 빈 목록·오류 안내 한 줄(+ 다시 시도 버튼).
class _Message extends StatelessWidget {
  const _Message({required this.text, this.actionLabel, this.onAction});

  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textBody,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            Pressable(
              onTap: onAction,
              pressedScale: 0.95,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.blue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  actionLabel!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
