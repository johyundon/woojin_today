import 'package:flutter/material.dart';

import '../../../services/screen_view_observer.dart';
import '../../../services/academic_schedule_service.dart';
import '../../../services/service_factory.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/field_row.dart';
import '../../notice/models/notice_item.dart';
import '../../notice/notice_detail_screen.dart';
import '../services/home_banner_items.dart';
import 'upcoming_event_card.dart';

/// "곧 챙길 것"의 학사일정과 공지. 2주 안의 학사일정, 최근 공지 순서로 한 줄씩
/// 보여준다. 공지를 누르면 그 공지 상세, 학사일정을 누르면 [onOpenCalendar]로
/// 간다. 보여줄 것이 없으면(불러오는 중·실패·데이터 없음) 아무것도 그리지 않는다.
class HomeNoticeList extends StatefulWidget {
  const HomeNoticeList({
    super.key,
    this.load,
    this.onOpenCalendar,
    this.now,
    this.hiddenEvent,
  });

  /// 목록을 불러오는 방법. 없으면 실제 공지·학사일정 서비스를 쓴다.
  /// 홈은 새 공지 확인이 끝난 뒤 불러오도록 이 값을 넘긴다.
  final Future<List<HomeBannerItem>> Function()? load;

  final VoidCallback? onOpenCalendar;

  /// 테스트용 오늘 날짜(D-day 계산).
  final DateTime Function()? now;

  /// 바로 위 줄에서 이미 보여 준 학사일정 제목. 또 보여 주지 않는다.
  final String? hiddenEvent;

  @override
  State<HomeNoticeList> createState() => _HomeNoticeListState();
}

class _HomeNoticeListState extends State<HomeNoticeList> {
  List<HomeBannerItem> _items = const [];

  DateTime _now() => (widget.now ?? DateTime.now)();

  /// 목록을 불러온 날짜.
  late DateTime _loadedOn;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// 홈은 매 분 다시 그린다. 날짜가 바뀌었으면 끝난 일정이 남지 않게 다시 불러온다.
  @override
  void didUpdateWidget(HomeNoticeList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!DateUtils.isSameDay(_loadedOn, _now())) _load();
  }

  Future<void> _load() async {
    _loadedOn = _now();
    final load =
        widget.load ??
        () => loadHomeBannerItems(
          notices: ServiceFactory.notice(),
          schedule: ServiceFactory.academicSchedule(),
          now: _now(),
        );
    try {
      final items = await load();
      if (mounted) setState(() => _items = items);
    } catch (e) {
      debugPrint('[Home] 공지·학사일정 불러오기 실패: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final item in _items)
          if (item.event case final event?
              when event.title != widget.hiddenEvent)
            _divided(_eventRow(event)),
        for (final item in _items)
          if (item.notice case final notice?) _divided(_noticeRow(notice)),
      ],
    );
  }

  /// 바로 위 줄과 나누는 선을 긋는다.
  Widget _divided(Widget row) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: UiColors.line, width: 1.5)),
    ),
    child: row,
  );

  Widget _eventRow(AcademicScheduleItem event) {
    final now = _now();
    final day = shownDay(event.start, event.end, now);
    return FieldRow(
      leading: FieldBubble.date(
        field: UiColors.purple,
        day: day.day,
        weekday: weekdayLabelsMonFirst[day.weekday - 1],
      ),
      title: event.title,
      subtitle: periodText(event.start, event.end, now),
      trailing: DdayTag(
        label: ddayLabel(event.start, event.end, now),
        due: isDueSoon(event.start, event.end, now),
      ),
      onTap: () => widget.onOpenCalendar?.call(),
    );
  }

  Widget _noticeRow(NoticeItem notice) => NoticeRow(
    notice: notice,
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.noticeDetail),
        builder: (_) => NoticeDetailScreen(notice: notice),
      ),
    ),
  );
}

/// 공지 한 줄. 오늘 화면과 챙길 것 화면이 같이 쓴다.
class NoticeRow extends StatelessWidget {
  const NoticeRow({super.key, required this.notice, required this.onTap});

  final NoticeItem notice;
  final VoidCallback onTap;

  /// "2026.11.06" → "11월 6일".
  static String _shortDate(String date) {
    final parts = date.split('.').map(int.tryParse).toList();
    return parts.length == 3 && !parts.contains(null)
        ? '${parts[1]}월 ${parts[2]}일'
        : date;
  }

  @override
  Widget build(BuildContext context) => FieldRow(
    leading: FieldBubble.icon(
      field: UiColors.pinkRed,
      icon: Icons.campaign_rounded,
    ),
    title: notice.title,
    subtitle: '${notice.tag.label} 공지, ${_shortDate(notice.date)}',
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
