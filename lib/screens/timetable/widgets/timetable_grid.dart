import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../utils/time_format.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/pressable.dart';
import '../course_filters.dart';
import '../grid_layout.dart';
import '../models/planned_course.dart';
import '../timetable_colors.dart';
import 'course_block.dart';

const double _hourLabelColumnWidth = 32;

/// 요일·시각이 없는 과목 줄의 높이(보통 글자 크기). 누르기 쉬운 44.
const double _untimedRowHeight = 44;

/// 빈 셀 탭으로 만든 "미확정" 시간 선택. 탭 하나 = 1시간 블록으로 단순화했다
/// (Figma의 드래그 리사이즈 핸들은 구현하지 않음 — course_block.dart 참고).
class PendingSlot {
  const PendingSlot({required this.day, required this.startHour});

  final Weekday day;
  final int startHour;

  int get startMinutes => startHour * 60;
  int get endMinutes => (startHour + 1) * 60;
}

/// 월~금 × 8~22시 주간 시간표 그리드. 주말 수업이 있으면 토·일 열이 늘어나고,
/// 요일·시각이 없는 과목은 격자 위에 한 줄로 보여 준다.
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
    this.onlyDay,
    this.now,
    this.fitClasses = false,
  });

  /// true면 모든 수업이 보이게 칸을 조금 줄이고, 그래도 아래에 수업이 남으면
  /// 몇 시까지 있는지 알려 준다. [scrollController]가 있어야 한다.
  final bool fitClasses;

  final List<PlannedCourse> courses;
  final PendingSlot? pendingSlot;
  final void Function(Weekday day, int startHour) onEmptyCellTap;
  final ValueChanged<PlannedCourse> onCourseTap;

  /// 오늘 요일 — 요일 헤더에서 오늘 칸만 강조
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

  /// 있으면 이 요일 하나만 넓게 보여 준다("오늘" 보기).
  final Weekday? onlyDay;

  /// 있으면 지금 시각에 빨간 줄을 긋는다. 매 분 다시 불러 줄을 옮긴다.
  final DateTime Function()? now;

  static const int _hourCount = gridEndHour - gridStartHour;

  @override
  Widget build(BuildContext context) {
    final preview = previewCourse;
    final only = onlyDay;
    final weekdays = only == null
        ? gridWeekdaysFor([...courses, ?preview])
        : [only];
    final colors = assignCourseColors(courses.map((c) => c.key));
    final layouts = buildBlockLayouts(courses, weekdays: weekdays);
    final untimed = coursesWithoutTime(courses);
    // 줄 높이만큼 격자를 줄여 전체 높이는 그대로 둔다(화면이 [viewportHeight]로
    // 남은 자리를 계산하므로, 더 커지면 아래로 넘친다).
    final untimedHeight = untimed.isEmpty
        ? 0.0
        : _untimedRowHeight + extraTextHeight(context, 17);

    // 편집 화면에서는 오른쪽 끝 과목의 ×가 잘리지 않게 자리를 남긴다.
    return Padding(
      padding: EdgeInsets.only(right: onCourseRemove == null ? 0 : 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (untimed.isNotEmpty)
            SizedBox(
              height: untimedHeight,
              child: _UntimedCourseRow(
                courses: untimed,
                colors: colors,
                onTap: onCourseTap,
                onRemove: onCourseRemove,
              ),
            ),
          _buildGridColumn(
            layouts,
            weekdays,
            colors,
            fitClasses
                ? fittedHourRowHeight(
                    context,
                    courses,
                    viewportHeight - untimedHeight,
                  )
                : gridHourRowHeightOf(context),
            math.max(0, viewportHeight - untimedHeight),
          ),
        ],
      ),
    );
  }

  Widget _buildGridColumn(
    List<CourseBlockLayout> layouts,
    List<Weekday> weekdays,
    Map<String, Color> colors,
    double rowHeight,
    double gridHeight,
  ) {
    // 처음 보이는 시각(9시나 이번 주 첫 수업)과 낮 12시.
    final starts = [
      for (final l in buildBlockLayouts(courses, weekdays: Weekday.values))
        l.startMinutes ~/ 60,
    ];
    final halfDayHours = {
      gridStartHour,
      9,
      if (starts.isNotEmpty) starts.reduce(math.min),
      12,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const SizedBox(width: _hourLabelColumnWidth),
            for (final day in weekdays)
              Expanded(
                child: _WeekdayLabel(
                  label: weekdayLabelsMonFirst[day.index],
                  isToday: day == today,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: gridHeight,
          child: _MoreClassesBelow(
            controller: fitClasses ? scrollController : null,
            lastEndMinutes: layouts.fold(
              0,
              (end, l) => math.max(end, l.endMinutes),
            ),
            rowHeight: rowHeight,
            child: SingleChildScrollView(
              controller: scrollController,
              padding: EdgeInsets.only(bottom: fitClasses ? gridEndGap : 0),
              child: SizedBox(
                height: _hourCount * rowHeight,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final columnWidth =
                        (constraints.maxWidth - _hourLabelColumnWidth) /
                        weekdays.length;
                    return Stack(
                      children: [
                        _buildHourLabelsAndLines(rowHeight, halfDayHours),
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
                              weekdays,
                            ),
                          ),
                        ),
                        // 줄은 과목 뒤로 지나가게 해 글자를 가리지 않는다.
                        if (now case final now?)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: _NowLine(
                                now: now,
                                rowHeight: rowHeight,
                                behind: true,
                              ),
                            ),
                          ),
                        for (final layout in layouts)
                          _positionedBlock(
                            layout,
                            weekdays,
                            colors[layout.course.key]!,
                            columnWidth,
                            rowHeight,
                          ),
                        if (onCourseRemove != null)
                          for (final layout in layouts)
                            _positionedRemoveButton(
                              layout,
                              weekdays,
                              columnWidth,
                              rowHeight,
                            ),
                        if (pendingSlot != null)
                          _positionedPreview(
                            pendingSlot!,
                            weekdays,
                            columnWidth,
                            rowHeight,
                          ),
                        if (previewCourse != null)
                          for (final layout in buildBlockLayouts([
                            previewCourse!,
                          ], weekdays: weekdays))
                            _positionedCoursePreview(
                              layout,
                              weekdays,
                              columnWidth,
                              rowHeight,
                            ),
                        if (now case final now?)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: _NowLine(
                                now: now,
                                rowHeight: rowHeight,
                                halfDayHours: halfDayHours,
                                dotX: switch (today) {
                                  final day? when weekdays.contains(day) =>
                                    _hourLabelColumnWidth +
                                        weekdays.indexOf(day) * columnWidth,
                                  _ => null,
                                },
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHourLabelsAndLines(double rowHeight, Set<int> halfDayHours) {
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
                  child: Text.rich(
                    // 13시부터는 1, 2, 3…으로 적고, 오전과 오후가 시작하는
                    // 자리에 "오전", "오후"를 붙인다.
                    TextSpan(
                      text: '${hour > 12 ? hour - 12 : hour}시',
                      children: [
                        if (halfDayHours.contains(hour))
                          TextSpan(
                            text: '\n${hour < 12 ? '오전' : '오후'}',
                            style: const TextStyle(fontSize: 11),
                          ),
                      ],
                    ),
                    style: const TextStyle(
                      color: UiColors.sub,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                      height: 1.35,
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    decoration: showHourLines
                        ? const BoxDecoration(
                            border: Border(
                              top: BorderSide(color: UiColors.line),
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
    List<Weekday> weekdays,
    Color color,
    double columnWidth,
    double rowHeight,
  ) {
    final columnIndex = weekdays.indexOf(layout.day);
    final top = _minutesToY(layout.startMinutes, rowHeight);
    final height = _minutesToY(layout.endMinutes, rowHeight) - top;
    return Positioned(
      left: _hourLabelColumnWidth + columnIndex * columnWidth,
      top: top,
      width: columnWidth,
      height: height,
      child: CourseBlock(
        layout: layout,
        color: color,
        removable: onCourseRemove != null,
        onTap: () => onCourseTap(layout.course),
      ),
    );
  }

  /// 블록 오른쪽 위 모서리에 붙은 18px "×". 블록 바깥으로 조금 나가더라도
  /// 누르는 범위가 44×44가 되도록 격자 전체 위에 따로 놓는다(블록 안에 두면
  /// 블록 밖 부분은 눌리지 않는다).
  Widget _positionedRemoveButton(
    CourseBlockLayout layout,
    List<Weekday> weekdays,
    double columnWidth,
    double rowHeight,
  ) {
    const hitSize = 44.0;
    const badgeSize = 18.0;
    // 블록의 보이는 오른쪽 위 모서리에서 오른쪽으로 5, 위로 5 나가게 둔다
    // (사용자 요청 2026-11-16: 모서리에 걸치도록 더 바깥으로).
    const inset = -3.0;
    final columnIndex = weekdays.indexOf(layout.day);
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
            decoration: BoxDecoration(
              color: UiColors.ink,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: const Icon(
              Icons.close_rounded,
              size: 11,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _positionedPreview(
    PendingSlot slot,
    List<Weekday> weekdays,
    double columnWidth,
    double rowHeight,
  ) {
    final columnIndex = weekdays.indexOf(slot.day);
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
    List<Weekday> weekdays,
    double columnWidth,
    double rowHeight,
  ) {
    final columnIndex = weekdays.indexOf(layout.day);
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
    List<Weekday> weekdays,
  ) {
    if (columnWidth <= 0) return;
    final columnIndex = (localPosition.dx / columnWidth).floor();
    if (columnIndex < 0 || columnIndex >= weekdays.length) return;
    final day = weekdays[columnIndex];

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

/// 요일·시각이 없는 과목을 격자 위에 옆으로 늘어놓는 줄. 누르면 격자의 블록과
/// 똑같이 동작하고, 편집 화면([onRemove]가 있을 때)에서는 ×로 뺄 수 있다.
class _UntimedCourseRow extends StatelessWidget {
  const _UntimedCourseRow({
    required this.courses,
    required this.colors,
    required this.onTap,
    required this.onRemove,
  });

  final List<PlannedCourse> courses;
  final Map<String, Color> colors;
  final ValueChanged<PlannedCourse> onTap;
  final ValueChanged<PlannedCourse>? onRemove;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: courses.length,
      separatorBuilder: (_, _) => const SizedBox(width: 6),
      itemBuilder: (_, i) => _chip(courses[i]),
    );
  }

  Widget _chip(PlannedCourse course) {
    final color = colors[course.key]!;
    final textColor = textColorOnBlock(color);
    final kind = looksOnline(course.room) ? '온라인' : '시간 미정';
    return Container(
      key: ValueKey('untimed-course-${course.key}'),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Pressable(
            onTap: () => onTap(course),
            child: Container(
              color: Colors.transparent,
              constraints: const BoxConstraints(maxWidth: 220),
              padding: EdgeInsets.fromLTRB(10, 0, onRemove == null ? 10 : 2, 0),
              // 글자 폭만큼만 차지하고 세로로는 가운데에 둔다.
              child: Center(
                widthFactor: 1,
                child: Text(
                  '$kind, ${course.courseName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.36,
                    height: 1.4,
                  ),
                ),
              ),
            ),
          ),
          if (onRemove != null)
            Pressable.icon(
              key: ValueKey('course-remove-${course.key}'),
              onTap: () => onRemove!(course),
              child: Container(
                width: 44,
                color: Colors.transparent,
                alignment: Alignment.center,
                child: Icon(Icons.close_rounded, size: 15, color: textColor),
              ),
            ),
        ],
      ),
    );
  }
}

/// 요일 헤더 글자 하나. 오늘이면 검은 칸에 흰 글자로 강조한다.
class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel({required this.label, required this.isToday});

  final String label;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26 + extraTextHeight(context, 18),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
          decoration: isToday
              ? BoxDecoration(
                  color: UiColors.ink,
                  borderRadius: BorderRadius.circular(13),
                )
              : null,
          child: Text(
            label,
            style: TextStyle(
              color: isToday ? Colors.white : UiColors.sub,
              fontSize: 14,
              fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
              height: 1.35,
            ),
          ),
        ),
      ),
    );
  }
}

/// 지금 시각의 빨간 줄. 왼쪽 끝에 "10:25"를 적고, 매 분 0초에 줄을 옮긴다.
/// 과목 뒤에 까는 줄([behind])과, 과목 위에 놓는 시각과 점으로 나눠 그린다.
/// 격자가 보여 주는 시간 밖이면 아무것도 그리지 않는다.
class _NowLine extends StatefulWidget {
  const _NowLine({
    required this.now,
    required this.rowHeight,
    this.behind = false,
    this.dotX,
    this.halfDayHours = const {},
  });

  final DateTime Function() now;
  final double rowHeight;

  /// 줄만 그릴지. false면 시각과 점만 그린다.
  final bool behind;

  /// 오늘 칸의 왼쪽 끝. 여기에 점을 찍는다. 오늘 칸이 없으면 null.
  final double? dotX;

  /// "오전", "오후"가 함께 적힌 시각들.
  final Set<int> halfDayHours;

  @override
  State<_NowLine> createState() => _NowLineState();
}

class _NowLineState extends State<_NowLine> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    _timer = Timer(Duration(seconds: 60 - DateTime.now().second), () {
      setState(() {});
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    final minutes = now.hour * 60 + now.minute;
    if (minutes < gridStartHour * 60 || minutes >= gridEndHour * 60) {
      return const SizedBox.shrink();
    }
    final y = (minutes - gridStartHour * 60) / 60 * widget.rowHeight;
    if (widget.behind) {
      return Stack(
        children: [
          Positioned(
            left: _hourLabelColumnWidth,
            right: 0,
            top: y - 1,
            height: 2,
            child: const ColoredBox(color: UiColors.red),
          ),
        ],
      );
    }
    final labelHeight = 18 * textGrowth(context);
    final dotX = widget.dotX;
    final tagged = widget.halfDayHours.contains(minutes ~/ 60);
    return Stack(
      key: const ValueKey('timetable-now-line'),
      children: [
        // 정각 무렵에는 옆의 시각 글자가 반쯤 삐져나와 가려 준다.
        if (minutes % 60 < (tagged ? 40 : 25))
          Positioned(
            left: 0,
            top: y - minutes % 60 / 60 * widget.rowHeight,
            width: _hourLabelColumnWidth - 2,
            height: (tagged ? 34 : 18) * textGrowth(context),
            child: const ColoredBox(color: UiColors.page),
          ),
        if (dotX != null)
          Positioned(
            left: dotX - 3,
            top: y - 5,
            width: 10,
            height: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: UiColors.red,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
          ),
        Positioned(
          left: 0,
          // 월요일 수업 글자를 가리지 않게 시각 칸 안에 머문다.
          width: _hourLabelColumnWidth - 1,
          top: math.max(0, y - labelHeight / 2),
          height: labelHeight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: UiColors.red,
              borderRadius: BorderRadius.circular(6),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                shortTime(minutes),
                semanticsLabel: '지금 ${koreanTime(minutes)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 격자 아래 끝을 흐려 시각 숫자가 뚝 잘려 보이지 않게 하고, 화면 아래에 수업이 더
/// 있으면 몇 시까지인지 알려 준다. 누르면 마지막 수업까지 내려간다.
class _MoreClassesBelow extends StatefulWidget {
  const _MoreClassesBelow({
    required this.controller,
    required this.lastEndMinutes,
    required this.rowHeight,
    required this.child,
  });

  /// null이면 아무것도 덧붙이지 않는다.
  final ScrollController? controller;
  final int lastEndMinutes;
  final double rowHeight;
  final Widget child;

  @override
  State<_MoreClassesBelow> createState() => _MoreClassesBelowState();
}

class _MoreClassesBelowState extends State<_MoreClassesBelow> {
  bool _more = false;

  double get _lastEnd =>
      (widget.lastEndMinutes / 60 - gridStartHour) * widget.rowHeight;

  void _update() {
    final controller = widget.controller;
    if (!mounted || controller == null || !controller.hasClients) return;
    final position = controller.position;
    final more = _lastEnd > position.pixels + position.viewportDimension + 0.5;
    if (more != _more) setState(() => _more = more);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (controller == null) return widget.child;
    // 칸 높이나 과목이 바뀌었을 수 있으니 그린 뒤에 다시 잰다.
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
    return NotificationListener<ScrollNotification>(
      onNotification: (_) {
        _update();
        return false;
      },
      child: Stack(
        children: [
          widget.child,
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: gridEndGap,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00FFFFFF), UiColors.page],
                    stops: [0, 0.8],
                  ),
                ),
              ),
            ),
          ),
          if (_more)
            Positioned(
              left: 0,
              right: 0,
              bottom: 6,
              child: Center(
                child: Pressable(
                  key: const ValueKey('timetable-more-below'),
                  onTap: () => controller.animateTo(
                    (_lastEnd -
                            controller.position.viewportDimension +
                            gridEndGap)
                        .clamp(0, controller.position.maxScrollExtent)
                        .toDouble(),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
                    decoration: BoxDecoration(
                      color: UiColors.ink,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${koreanTime(widget.lastEndMinutes)}까지 수업이 있어요',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
