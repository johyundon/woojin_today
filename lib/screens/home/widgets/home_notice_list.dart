import 'package:flutter/material.dart';

import '../../../services/screen_view_observer.dart';
import '../../../theme/ui_colors.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/field_row.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/word_text.dart';
import '../../notice/models/notice_item.dart';
import '../../notice/notice_detail_screen.dart';
import 'home_section.dart';

/// 홈의 "학교 공지". 누르면 그 공지 상세로 간다. 다 불러왔는데
/// 하나도 없으면 못 받은 것이라 그렇게 알리고, 불러오는 중에는 그리지 않는다.
class HomeNoticeList extends StatelessWidget {
  const HomeNoticeList({
    super.key,
    required this.notices,
    required this.loaded,
    required this.now,
    this.read = const {},
    this.onOpened,
    required this.onMore,
  });

  final List<NoticeItem> notices;
  final bool loaded;

  final DateTime now;

  /// 이미 읽은 공지의 키([NoticeItem.key]).
  final Set<String> read;

  /// 공지 하나를 열 때.
  final ValueChanged<NoticeItem>? onOpened;

  /// 공지사항 화면을 연다.
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    if (notices.isEmpty && !loaded) return const SizedBox.shrink();
    return HomeSection(
      title: '학교 공지',
      moreLabel: '모두 보기',
      onMore: onMore,
      child: Column(
        children: [
          if (notices.isEmpty)
            Pressable(
              onTap: onMore,
              pressedScale: 0.98,
              child: Container(
                width: double.infinity,
                color: UiColors.card,
                padding: const EdgeInsets.only(top: 2, bottom: 12),
                child: const WordText(
                  '공지를 불러오지 못했어요. 눌러서 다시 확인해 주세요.',
                  style: rowSubStyle,
                ),
              ),
            ),
          for (final (i, notice) in notices.indexed)
            Pressable(
              onTap: () {
                onOpened?.call(notice);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(
                      name: ScreenNames.noticeDetail,
                    ),
                    builder: (_) => NoticeDetailScreen(notice: notice),
                  ),
                );
              },
              pressedScale: 0.98,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: UiColors.card,
                  border: i == 0
                      ? null
                      : const Border(top: BorderSide(color: UiColors.line)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: keepWords(notice.title),
                        semanticsLabel: notice.title,
                        children: [
                          if (isFreshNotice(notice, now) &&
                              !read.contains(notice.key))
                            const TextSpan(
                              text: ' N',
                              semanticsLabel: ' 새 글',
                              style: TextStyle(
                                color: UiColors.dueSoft,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: rowTitleStyle,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${notice.tag.label}, ${shortNoticeDate(notice.date)}',
                      style: rowSubStyle,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 게시판이 새 글이라고 했고 오늘이나 어제 올라온 공지인지. 게시판의 표시만으로는
/// 며칠 지난 글까지 모두 새 글이 되어 홈에서 구분되지 않는다.
bool isFreshNotice(NoticeItem notice, DateTime now) {
  final parts = notice.date.split('.').map(int.tryParse).nonNulls.toList();
  if (!notice.isNew || parts.length != 3) return false;
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  return !DateTime(parts[0], parts[1], parts[2]).isBefore(yesterday);
}

/// "2026.11.06" → "11월 6일".
String shortNoticeDate(String date) {
  final parts = date.split('.').map(int.tryParse).toList();
  return parts.length == 3 && !parts.contains(null)
      ? '${parts[1]}월 ${parts[2]}일'
      : date;
}

/// 일정 화면의 공지 한 줄.
class NoticeRow extends StatelessWidget {
  const NoticeRow({super.key, required this.notice, required this.onTap});

  final NoticeItem notice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FieldRow(
    leading: FieldBubble.icon(
      field: UiColors.pinkRed,
      icon: Icons.campaign_rounded,
    ),
    title: notice.title,
    subtitle: '${notice.tag.label} 공지, ${shortNoticeDate(notice.date)}',
    trailing: notice.isNew
        ? Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: UiColors.red,
              shape: BoxShape.circle,
            ),
          )
        : null,
    onTap: onTap,
  );
}
