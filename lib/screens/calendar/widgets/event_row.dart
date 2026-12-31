import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/school_break.dart';
import '../../home/widgets/home_object.dart';
import '../../home/widgets/upcoming_events.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/color_tile.dart';
import '../../../widgets/field_row.dart';
import '../models/calendar_event.dart';
import 'calendar_circle_grid.dart';
import 'ringing_bell.dart';
import '../../../widgets/word_text.dart';

/// 일정 한 줄: 일정 색 위의 날짜, 제목과 날짜(장소가 있으면 장소), 남은 날("D-2"), 알림 종. 줄을
/// 누르면 상세 팝업이 열리고, 종을 누르면 알림 설정 창이 열린다(일정 화면이 처리).
/// 바탕 카드는 쓰는 쪽에서 깐다.
class EventRow extends StatelessWidget {
  const EventRow({
    required this.event,
    required this.onReminderToggled,
    required this.onTap,
    this.now,
    this.featured = false,
    super.key,
  });

  final CalendarEvent event;

  /// 종 버튼을 눌렀을 때 호출된다(true = 켜려는 시도, false = 끄기).
  final ValueChanged<bool> onReminderToggled;

  /// 카드를 눌렀을 때(상세 팝업 열기).
  final VoidCallback onTap;

  /// "지금"(테스트에서 고정할 수 있게). null이면 실제 현재 시각.
  final DateTime? now;

  /// 줄 대신 남보라 큰 칸으로 그린다(가장 가까운 일정 하나).
  final bool featured;

  /// 아직 안 울린 알림 시각들(이른 것부터).
  List<DateTime> get _upcomingReminders {
    final current = now ?? DateTime.now();
    return event.reminderAts.where((t) => t.isAfter(current)).toList()..sort();
  }

  bool _isOver(DateTime today) =>
      DateTime(
        event.endDate.year,
        event.endDate.month,
        event.endDate.day + 1,
      ).compareTo(today) <=
      0;

  /// 끝난 일정이면 기간 그대로("12월 11일부터 17일까지"), 아니면 홈과 같은 말로
  /// 적는다(진행 중이면 "12월 17일까지").
  String get _periodText => periodText(
    event.startDate,
    event.endDate,
    _isOver(now ?? DateTime.now()) ? event.startDate : now ?? DateTime.now(),
  );

  /// 장소가 있으면 장소, 없으면 기간.
  String get _subtitle {
    final location = event.location;
    return location == null || location.isEmpty ? _periodText : location;
  }

  @override
  Widget build(BuildContext context) {
    final upcoming = _upcomingReminders;
    final current = now ?? DateTime.now();
    final start = event.startDate;
    final end = event.endDate;
    final over = _isOver(current);
    // 색 칸의 날짜: 진행 중이면 끝나는 날, 끝난 일정은 시작한 날.
    final day = over ? start : shownDay(start, end, current);
    // 이미 시작한 방학은 서두를 일이 아니라 빨갛게 알리지 않는다.
    final dday = over ? '끝남' : ddayLabel(start, end, current);
    if (featured) return _tile(dday, upcoming);
    final due =
        !over &&
        isDueSoon(start, end, current) &&
        !(isBreakPeriod(event.title) && start.isBefore(current));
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
              field: UiField(event.color, onEventColor(event.color)),
              day: day.day,
              weekday: weekdayLabelsMonFirst[day.weekday - 1],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 길어도 자르지 않고 끝까지 보여 준다.
                  WordText(event.title, style: rowTitleStyle),
                  const SizedBox(height: 2),
                  WordText(_subtitle, style: rowSubStyle),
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
            DdayTag(label: dday, due: due),
            _bell(UiColors.blue, UiColors.navOff),
          ],
        ),
      ),
    );
  }

  Widget _bell(Color on, Color off) => Pressable(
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
        activeColor: on,
        inactiveColor: off,
      ),
    ),
  );

  /// 홈의 작은 칸과 같은 남보라 칸: 남은 날, 제목, 날짜, 종과 그림.
  Widget _tile(String dday, List<DateTime> upcoming) => ColorTile(
    vivid: true,
    object: HomeObject.forEvent(event.title),
    objectSize: 92,
    onTap: onTap,
    child: Stack(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: 104,
            minWidth: double.infinity,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(dday, style: tileLabelStyle.copyWith(color: onIndigoSoft)),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.only(right: 48),
                child: FitTitle(
                  event.title,
                  style: tileTitleStyle.copyWith(
                    color: Colors.white,
                    fontSize: event.title.length > 14 ? 19 : 23,
                    letterSpacing: -0.7,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 92),
                child: WordText(
                  _subtitle,
                  style: rowSubStyle.copyWith(color: onIndigoSoft),
                ),
              ),
              if (upcoming.isNotEmpty) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 92),
                  child: _NextReminderChip(
                    next: upcoming.first,
                    more: upcoming.length - 1,
                  ),
                ),
              ],
            ],
          ),
        ),
        // 44x44 종이 칸 모서리에 붙어 보이게 안쪽 여백만큼 밖으로 민다.
        Positioned(
          right: -8,
          top: -8,
          child: _bell(Colors.white, Colors.white),
        ),
      ],
    ),
  );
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
