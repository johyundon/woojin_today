import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/pressable.dart';

/// 가로로 넘기는 날짜 줄. 주말까지 포함해 오늘 [daysBefore]일
/// 전부터 [daysAfter]일 뒤까지 보여주고, 처음에는 오늘이 왼쪽 끝에 오게 놓는다. 양쪽
/// 날짜이 화면 끝에서 잘려 보이도록 화면 가장자리까지 그린다(넘길 수 있다는 표시).
class CafeteriaDateStrip extends StatefulWidget {
  const CafeteriaDateStrip({
    required this.selectedDate,
    required this.today,
    required this.onDaySelected,
    super.key,
  });

  final DateTime selectedDate;
  final DateTime today;
  final ValueChanged<DateTime> onDaySelected;

  static const int daysBefore = 7;
  static const int daysAfter = 13;

  /// 날짜 너비와 날짜 사이 간격, 줄 왼쪽 여백.
  static const double chipWidth = 46;
  static const double gap = 6;
  static const double sidePadding = 16;

  @override
  State<CafeteriaDateStrip> createState() => _CafeteriaDateStripState();
}

class _CafeteriaDateStripState extends State<CafeteriaDateStrip> {
  // 오늘 날짜이 왼쪽 여백 바로 뒤에 오도록 처음 스크롤 위치를 잡는다.
  late final ScrollController _controller = ScrollController(
    initialScrollOffset:
        CafeteriaDateStrip.daysBefore *
        (CafeteriaDateStrip.chipWidth + CafeteriaDateStrip.gap),
  );

  @override
  void didUpdateWidget(CafeteriaDateStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (DateUtils.isSameDay(oldWidget.selectedDate, widget.selectedDate))
      return;
    // 안내의 버튼으로 날짜를 넘겼을 때 고른 날짜이 화면 밖이면 보이게 옮긴다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      const step = CafeteriaDateStrip.chipWidth + CafeteriaDateStrip.gap;
      final index =
          DateUtils.dateOnly(widget.selectedDate)
              .difference(DateUtils.dateOnly(widget.today))
              .inDays +
          CafeteriaDateStrip.daysBefore;
      final position = _controller.position;
      final left = index * step;
      final right = left + step + CafeteriaDateStrip.sidePadding;
      if (left >= position.pixels &&
          right <= position.pixels + position.viewportDimension) {
        return;
      }
      _controller.animateTo(
        left.clamp(0, position.maxScrollExtent),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final first = widget.today.subtract(
      Duration(days: CafeteriaDateStrip.daysBefore),
    );
    final count =
        CafeteriaDateStrip.daysBefore + CafeteriaDateStrip.daysAfter + 1;

    return SizedBox(
      // 날짜 높이(약 57) + 위아래 여유.
      height: 66 + extraTextHeight(context, 39),
      child: ListView.separated(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: CafeteriaDateStrip.sidePadding,
          vertical: 4,
        ),
        itemCount: count,
        separatorBuilder: (_, _) =>
            const SizedBox(width: CafeteriaDateStrip.gap),
        itemBuilder: (context, i) {
          // DST 등으로 시각이 어긋나지 않게 날짜만으로 만든다.
          final date = DateTime(first.year, first.month, first.day + i);
          return _DayChip(
            date: date,
            isToday: DateUtils.isSameDay(date, widget.today),
            selected: DateUtils.isSameDay(date, widget.selectedDate),
            onTap: () => widget.onDaySelected(date),
          );
        },
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.date,
    required this.isToday,
    required this.selected,
    required this.onTap,
  });

  final DateTime date;
  final bool isToday;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final circle = 38 + extraTextHeight(context, 20);
    return Pressable(
      onTap: onTap,
      pressedScale: 0.9,
      child: Container(
        width: CafeteriaDateStrip.chipWidth,
        // 빈 곳도 눌리게 투명 바탕을 깐다.
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isToday ? '오늘' : weekdayLabelsMonFirst[date.weekday - 1],
              style: TextStyle(
                color: isToday
                    ? UiColors.ink
                    : date.weekday == DateTime.sunday
                    ? UiColors.sunday
                    : UiColors.sub,
                fontSize: 12.5,
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: circle,
              height: circle,
              alignment: Alignment.center,
              decoration: selected
                  ? const BoxDecoration(
                      color: UiColors.ink,
                      shape: BoxShape.circle,
                    )
                  : null,
              child: Text(
                '${date.day}',
                style: TextStyle(
                  color: selected ? Colors.white : UiColors.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.34,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
