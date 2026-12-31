import 'package:flutter/material.dart';

import '../../../services/notice_service.dart';
import '../../../services/screen_view_observer.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/app_card.dart';
import '../../mileage/widgets/mileage_target_confirm_dialog.dart';
import '../models/notice_item.dart';
import '../notice_detail_screen.dart';
import 'notice_tag_chips.dart';
import '../../../widgets/word_text.dart';

/// 공지 카드 한 건 — 분류 칩(필독/학사/장학...) + 새 글 점 + 북마크, 제목,
/// "발행처 · MM.DD".
///
/// [NoticeItem.scholarshipNotice]가 있으면(마일리지 "대상자" 공지) 카드를
/// 눌렀을 때 기존 마일리지 화면의 "대상자 확인" 다이얼로그가 열리고, 없으면
/// [NoticeDetailScreen]으로 이동한다.
class NoticeListCard extends StatelessWidget {
  const NoticeListCard({
    required this.notice,
    required this.bookmarked,
    required this.unread,
    required this.onBookmarkTap,
    required this.onOpened,
    this.detailService,
    this.matchSnippet,
    super.key,
  });

  final NoticeItem notice;
  final bool bookmarked;

  /// 아직 안 읽은 새 글이면 true — 분류 칩 옆에 빨간 점을 그린다.
  final bool unread;
  final VoidCallback onBookmarkTap;

  /// 카드를 눌러 공지를 열 때(상세 화면/대상자 확인 창 이동 직전) 호출된다.
  final VoidCallback onOpened;

  /// 상세 화면이 본문을 받을 때 쓸 서비스(테스트에서 가짜를 넘긴다).
  final NoticeServiceBase? detailService;

  /// 검색어가 제목이 아니라 본문에 있을 때 보여줄 본문 한 줄. null이면 안 보인다.
  final String? matchSnippet;

  /// 새 글 점과 꺼진 북마크 아이콘.
  static const _unreadDot = UiColors.red;
  static const _bookmarkOff = UiColors.navOff;

  /// "2026.10.08" → "10.08".
  String get _shortDate {
    final parts = notice.date.split('.');
    return parts.length == 3 ? '${parts[1]}.${parts[2]}' : notice.date;
  }

  void _open(BuildContext context) {
    onOpened();
    final scholarship = notice.scholarshipNotice;
    if (scholarship != null) {
      showMileageTargetConfirmDialog(context, notice: scholarship);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.noticeDetail),
        builder: (_) =>
            NoticeDetailScreen(notice: notice, service: detailService),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => _open(context),
      pressedScale: 0.97,
      pressedOpacity: 0.85,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        // 안 읽은 새 글만 흰 카드로 도드라지게 한다.
        decoration: appCardBox(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 25 + extraTextHeight(context, 17),
              child: Row(
                children: [
                  NoticeTagChips(notice: notice),
                  if (unread) ...[
                    const SizedBox(width: 6),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: _unreadDot,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                  const Spacer(),
                  // 아이콘은 22지만 누르기 쉽게 왼쪽으로 넓힌 영역을 받는다.
                  Pressable.icon(
                    onTap: onBookmarkTap,
                    child: SizedBox(
                      width: 40,
                      height: 25 + extraTextHeight(context, 17),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          transitionBuilder: (child, animation) =>
                              ScaleTransition(scale: animation, child: child),
                          child: Icon(
                            bookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            key: ValueKey(bookmarked),
                            size: 22,
                            color: bookmarked ? AppColors.blue : _bookmarkOff,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            WordText(
              notice.title,
              style: const TextStyle(
                color: AppColors.textStrong,
                fontSize: 17,
                height: 1.4,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              '${notice.author} · $_shortDate',
              style: const TextStyle(
                color: AppColors.textBody,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            if (matchSnippet != null) ...[
              const SizedBox(height: 9),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.blueSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: '본문  ',
                        style: TextStyle(
                          color: AppColors.blueText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(text: matchSnippet),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textBody,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
