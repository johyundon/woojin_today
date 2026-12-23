import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/pressable.dart';
import '../grid_layout.dart';
import '../models/planned_course.dart';
import '../timetable_colors.dart';
import 'course_block.dart';

const double _hourLabelColumnWidth = 22;

/// 빈 셀 탭으로 만든 "미확정" 시간 선택. 탭 하나 = 1시간 블록으로 단순화했다
/// (Figma의 드래그 리사이즈 핸들은 구현하지 않음 — course_block.dart 참고).
class PendingSlot {
  const PendingSlot({required this.day, required this.startHour});

  final Weekday day;
  final int startHour;

  int get startMinutes => startHour * 60;
  int get endMinutes => (startHour + 1) * 60;
}

/// 월~금 × 8~22시 주간 시간표 그리드.
class TimetableGrid extends StatelessWidget {
  const TimetableGrid({
    super.key,
    required this.courses,
    required this.pendingSlot,
    required this.onEmptyCellTap,
    required this.onCourseTap,
    this.today,
    this.viewportHeight = 320,
    this.showHourLines = true,
    this.onCourseRemove,
    this.previewCourse,
    this.previewConflicts = false,
    this.scrollController,
  });

  final List<PlannedCourse> courses;
  final PendingSlot? pendingSlot;
  final void Function(Weekday day, int startHour) onEmptyCellTap;
  final ValueChanged<PlannedCourse> onCourseTap;

  /// 오늘 요일. 월~금 밖(주말)이면 null — 요일 헤더에서 오늘 칸만 강조
  /// 표시하는 데 쓴다.
  final Weekday? today;

  /// 그리드(8~22시 전체 896px)에서 실제로 보여줄 스크롤 뷰포트 높이. 핸들
  /// 드래그로 조절하는 값을 받는다 — 기본값 320은 기존 고정값과 동일.
  final double viewportHeight;

  /// 시간 가로줄을 그릴지. 시안(2152-1429)의 빈 시간표에는 가로줄이 없어서,
  /// 과목이 하나도 없을 때는 끈다.
  final bool showHourLines;

  /// 있으면 과목 블록 오른쪽 위에 딱 붙은 "×"를 그리고, 누르면 그 과목을
  /// 뺀다("시간표 만들기" 편집 화면, 2026-11-16). 누르는 범위는 44×44.
  final ValueChanged<PlannedCourse>? onCourseRemove;

  /// "시간표 만들기" 목록에서 눌러 펼친(아직 담지 않은) 과목. 있으면 그 과목이
  /// 들어갈 자리에 회색 반투명 블록을 겹쳐 그린다(미리보기, 사용자 요청
  /// 2026-11-19). 누를 수 없고, 이미 있는 과목과 겹치면 겹친 그대로 보인다.
  final PlannedCourse? previewCourse;

  /// 미리보기 과목이 이미 담은 과목과 겹치는지. true면 과목명 없이 회색 자리만 그린다
  /// ("담기"를 눌러 겹침 확인창이 떠 있는 동안).
  final bool previewConflicts;

  /// 격자 세로 스크롤. 미리보기 자리로 스크롤을 옮길 때 화면이 쓴다.
  final ScrollController? scrollController;

  static const int _hourCount = gridEndHour - gridStartHour;

  @override
  Widget build(BuildContext context) {
    final layouts = buildBlockLayouts(courses);

    return _buildGridColumn(layouts, gridHourRowHeightOf(context));
  }

  Widget _buildGridColumn(List<CourseBlockLayout> layouts, double rowHeight) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const SizedBox(width: _hourLabelColumnWidth),
            for (var i = 0; i < gridWeekdays.length; i++)
              Expanded(
                child: _WeekdayLabel(
                  label: weekdayLabelsWeekdaysOnly[i],
                  isToday: gridWeekdays[i] == today,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: viewportHeight,
          child: SingleChildScrollView(
            controller: scrollController,
            child: SizedBox(
              height: _hourCount * rowHeight,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final columnWidth =
                      (constraints.maxWidth - _hourLabelColumnWidth) / 5;
                  return Stack(
                    children: [
                      _buildHourLabelsAndLines(rowHeight),
                      Positioned(
                        left: _hourLabelColumnWidth,
                        top: 0,
                        right: 0,
                        bottom: 0,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTapUp: (details) => _handleTap(
                            details.localPosition,
                            columnWidth,
                            rowHeight,
                            layouts,
                          ),
                        ),
                      ),
                      for (final layout in layouts)
                        _positionedBlock(layout, columnWidth, rowHeight),
                      if (onCourseRemove != null)
                        for (final layout in layouts)
                          _positionedRemoveButton(
                            layout,
                            columnWidth,
                            rowHeight,
                          ),
                      if (pendingSlot != null)
                        _positionedPreview(
                          pendingSlot!,
                          columnWidth,
                          rowHeight,
                        ),
                      if (previewCourse != null)
                        for (final layout in buildBlockLayouts([
                          previewCourse!,
                        ]))
                          _positionedCoursePreview(
                            layout,
                            columnWidth,
                            rowHeight,
                          ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHourLabelsAndLines(double rowHeight) {
    return Column(
      children: [
        for (var hour = gridStartHour; hour < gridEndHour; hour++)
          SizedBox(
            height: rowHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _hourLabelColumnWidth,
                  child: Text(
                    '$hour',
                    style: const TextStyle(
                      color: TimetableColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    decoration: showHourLines
                        ? const BoxDecoration(
                            border: Border(
                              top: BorderSide(color: TimetableColors.gridLine),
                            ),
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _positionedBlock(
    CourseBlockLayout layout,
    double columnWidth,
    double rowHeight,
  ) {
    final columnIndex = gridColumnIndexOf(layout.day)!;
    final top = _minutesToY(layout.startMinutes, rowHeight);
    final height = _minutesToY(layout.endMinutes, rowHeight) - top;
    return Positioned(
      left: _hourLabelColumnWidth + columnIndex * columnWidth,
      top: top,
      width: columnWidth,
      height: height,
      child: CourseBlock(
        layout: layout,
        onTap: () => onCourseTap(layout.course),
      ),
    );
  }

  /// 블록 오른쪽 위 모서리에 붙은 18px "×". 블록 바깥으로 조금 나가더라도
  /// 누르는 범위가 44×44가 되도록 격자 전체 위에 따로 놓는다(블록 안에 두면
  /// 블록 밖 부분은 눌리지 않는다).
  Widget _positionedRemoveButton(
    CourseBlockLayout layout,
    double columnWidth,
    double rowHeight,
  ) {
    const hitSize = 44.0;
    const badgeSize = 18.0;
    // 블록의 보이는 오른쪽 위 모서리에서 오른쪽으로 5, 위로 5 나가게 둔다
    // (사용자 요청 2026-11-16: 모서리에 걸치도록 더 바깥으로).
    const inset = -3.0;
    final columnIndex = gridColumnIndexOf(layout.day)!;
    final blockLeft = _hourLabelColumnWidth + columnIndex * columnWidth;
    final top = _minutesToY(layout.startMinutes, rowHeight);
    final badgeCenterX = blockLeft + columnWidth - inset - badgeSize / 2;
    final badgeCenterY = top + inset + badgeSize / 2;
    return Positioned(
      left: badgeCenterX - hitSize / 2,
      top: badgeCenterY - hitSize / 2,
      width: hitSize,
      height: hitSize,
      child: Pressable.icon(
        key: ValueKey('course-remove-${layout.course.key}'),
        onTap: () => onCourseRemove!(layout.course),
        child: Container(
          color: Colors.transparent,
          alignment: Alignment.center,
          child: Container(
            width: badgeSize,
            height: badgeSize,
            decoration: const BoxDecoration(
              color: Color(0x59000000),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.close_rounded,
              size: 13,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _positionedPreview(
    PendingSlot slot,
    double columnWidth,
    double rowHeight,
  ) {
    final columnIndex = gridColumnIndexOf(slot.day);
    if (columnIndex == null) return const SizedBox.shrink();
    final top = _minutesToY(slot.startMinutes, rowHeight);
    final height = _minutesToY(slot.endMinutes, rowHeight) - top;
    return Positioned(
      left: _hourLabelColumnWidth + columnIndex * columnWidth,
      top: top,
      width: columnWidth,
      height: height,
      child: const CourseBlockPreview(),
    );
  }

  Widget _positionedCoursePreview(
    CourseBlockLayout layout,
    double columnWidth,
    double rowHeight,
  ) {
    final columnIndex = gridColumnIndexOf(layout.day)!;
    final top = _minutesToY(layout.startMinutes, rowHeight);
    final height = _minutesToY(layout.endMinutes, rowHeight) - top;
    return Positioned(
      left: _hourLabelColumnWidth + columnIndex * columnWidth,
      top: top,
      width: columnWidth,
      height: height,
      child: IgnorePointer(
        child: CourseSlotPreview(layout: layout, conflict: previewConflicts),
      ),
    );
  }

  double _minutesToY(int minutes, double rowHeight) {
    return (minutes - gridStartHour * 60) / 60 * rowHeight;
  }

  void _handleTap(
    Offset localPosition,
    double columnWidth,
    double rowHeight,
    List<CourseBlockLayout> layouts,
  ) {
    if (columnWidth <= 0) return;
    final columnIndex = (localPosition.dx / columnWidth).floor();
    if (columnIndex < 0 || columnIndex >= gridWeekdays.length) return;
    final day = gridWeekdays[columnIndex];

    final hour = gridStartHour + (localPosition.dy / rowHeight).floor();
    if (hour < gridStartHour || hour >= gridEndHour) return;

    final tapStart = hour * 60;
    final tapEnd = tapStart + 60;
    final overlapsExisting = layouts.any(
      (l) => l.day == day && l.startMinutes < tapEnd && l.endMinutes > tapStart,
    );
    // 이미 확정된 블록이 있는 칸이면 무시한다 — 지우려면 블록의 ×를 써야 한다.
    if (overlapsExisting) return;

    onEmptyCellTap(day, hour);
  }
}

/// 요일 헤더 글자 하나(v7 디자인 23: 12/800 회색). 오늘이면 디자인 16처럼
/// 파란 바탕(모서리 8) + 흰 글자로 강조한다.
class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel({required this.label, required this.isToday});

  final String label;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      alignment: Alignment.center,
      decoration: isToday
          ? BoxDecoration(
              color: AppColors.blue,
              borderRadius: BorderRadius.circular(8),
            )
          : null,
      child: Text(
        label,
        style: TextStyle(
          color: isToday ? Colors.white : TimetableColors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          height: 1.4,
        ),
      ),
    );
  }
}
