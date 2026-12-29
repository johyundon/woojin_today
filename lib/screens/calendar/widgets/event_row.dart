import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../theme/ui_colors.dart';
import '../../timetable/timetable_colors.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/field_row.dart';
import '../models/calendar_event.dart';
import 'calendar_circle_grid.dart';
import 'ringing_bell.dart';

/// 일정 한 줄: 일정 색 위의 날짜, 제목과 날짜(장소가 있으면 장소), 남은 날("D-2"), 알림 종. 줄을
/// 누르면 상세 팝업이 열리고, 종을 누르면 알림 설정 창이 열린다(일정 화면이 처리).
/// 바탕 카드는 쓰는 쪽에서 깐다.
class EventRow extends StatelessWidget {
  const EventRow({
    required this.event,
    required this.onReminderToggled,
    required this.onTap,
    this.highlight = false,
    this.now,
    super.key,
  });

  final CalendarEvent event;

  /// 종 버튼을 눌렀을 때 호출된다(true = 켜려는 시도, false = 끄기).
  final ValueChanged<bool> onReminderToggled;

  /// 카드를 눌렀을 때(상세 팝업 열기).
  final VoidCallback onTap;

  /// 가장 가까운 일정이면 true. 남은 날을 빨갛게 적는다.
  final bool highlight;

  /// "지금"(테스트에서 고정할 수 있게). null이면 실제 현재 시각.
  final DateTime? now;

  /// 아직 안 울린 알림 시각들(이른 것부터).
  List<DateTime> get _upcomingReminders {
    final current = now ?? DateTime.now();
    return event.reminderAts.where((t) => t.isAfter(current)).toList()..sort();
  }

  /// "D-2", "오늘", 이미 시작했으면 "진행 중", 다 끝났으면 "끝남".
  String get _dday {
    DateTime utc(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    final today = utc(now ?? DateTime.now());
    final start = utc(event.startDate);
    if (start.isAfter(today)) return 'D-${start.difference(today).inDays}';
    if (start == today) return '오늘';
    return utc(event.endDate).isBefore(today) ? '끝남' : '진행 중';
  }

  String get _periodText {
    String md(DateTime d) => '${d.month}월 ${d.day}일';
    final start = event.startDate;
    return DateUtils.isSameDay(start, event.endDate)
        ? '${md(start)} ${weekdayLabelsMonFirst[start.weekday - 1]}요일'
        : '${md(start)} ~ ${md(event.endDate)}';
  }

  /// 장소가 있으면 장소, 없으면 기간.
  String get _subtitle {
    final location = event.location;
    return location == null || location.isEmpty ? _periodText : location;
  }

  @override
  Widget build(BuildContext context) {
    final upcoming = _upcomingReminders;
    return Pressable(
      onTap: onTap,
      pressedOpacity: 0.75,
      child: Container(
        // 빈 곳도 눌리게 투명 바탕을 깐다.
        color: Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            FieldBubble.date(
              field: UiField(
                event.color,
                onEventColor(event.color),
                blockEdgeColor(event.color),
              ),
              day: event.startDate.day,
              weekday: weekdayLabelsMonFirst[event.startDate.weekday - 1],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: rowTitleStyle,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: rowSubStyle,
                  ),
                  if (upcoming.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    _NextReminderChip(
                      next: upcoming.first,
                      more: upcoming.length - 1,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            DdayTag(label: _dday, due: highlight),
            Pressable(
              onTap: () => onReminderToggled(!event.hasReminder),
              pressedScale: 0.88,
              haptic: HapticFeedback.lightImpact,
              // 손을 떼면 살짝 커졌다가 제자리로 튕기듯 돌아온다.
              releaseCurve: Curves.easeOutBack,
              releaseDuration: const Duration(milliseconds: 260),
              child: Container(
                width: 44,
                height: 44,
                color: Colors.transparent,
                alignment: Alignment.center,
                child: RingingBell(
                  active: event.hasReminder,
                  size: 22,
                  activeColor: UiColors.blue,
                  inactiveColor: UiColors.navOff,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 날짜 아래의 "🔔 11.18 오후 10시 +2" 칩. 다음에 울릴 알림 하나와, 그 뒤로
/// 남은 알림 수를 보여준다.
class _NextReminderChip extends StatelessWidget {
  const _NextReminderChip({required this.next, required this.more});

  final DateTime next;
  final int more;

  String get _text {
    final date = '${next.month}.${next.day}';
    final hour = next.hour % 12 == 0 ? 12 : next.hour % 12;
    final time =
        '${next.hour < 12 ? '오전' : '오후'} $hour시'
        '${next.minute == 0 ? '' : ' ${next.minute}분'}';
    final extra = more > 0 ? ' +$more' : '';
    return '$date $time$extra';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: UiColors.chip,
        borderRadius: BorderRadius.circular(6),
      ),
      // 글자를 키워 자리가 모자라면 자르지 않고 줄인다.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.notifications_rounded,
              size: 11,
              color: UiColors.blue,
            ),
            const SizedBox(width: 3),
            Text(
              _text,
              style: const TextStyle(
                color: UiColors.blueText,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
