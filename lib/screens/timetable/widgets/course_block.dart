import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';
import '../grid_layout.dart';
import '../timetable_colors.dart';

/// 그리드 위의 색깔 강의 블록 하나. 누르면 과목 상세가 열린다.
class CourseBlock extends StatelessWidget {
  const CourseBlock({
    super.key,
    required this.layout,
    required this.color,
    required this.onTap,
  });

  final CourseBlockLayout layout;
  final Color color;
  final VoidCallback onTap;

  static const double _margin = 2;
  static const double _padding = 5;

  @override
  Widget build(BuildContext context) {
    final textColor = textColorOnBlock(color);
    return Pressable(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) =>
            _block(context, constraints.biggest, color, textColor),
      ),
    );
  }

  Widget _block(BuildContext context, Size size, Color color, Color textColor) {
    // 1시간 15분 수업은 과목명 두 줄과 강의실이, 50분 수업은 과목명과 강의실이
    // 보통 줄 간격으로는 조금 모자라 글자가 잘린다. 모자란 만큼 줄 간격을 좁힌다.
    final textHeight = size.height - 2 * (_margin + _padding);
    final double lineHeight;
    if (textGrowth(context) > 1 || textHeight >= 3 * 12 * 1.4) {
      lineHeight = 1.4;
    } else {
      lineHeight = textHeight >= 2 * 12 * 1.25 ? 1.25 : 1.15;
    }
    final nameStyle = TextStyle(
      color: textColor,
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.36,
      height: lineHeight,
    );
    // 과목명이 한 줄이고 세 줄이 들어가면 강의실을 두 줄까지 보여 준다.
    final name = TextPainter(
      text: TextSpan(
        text: layout.course.courseName,
        style: DefaultTextStyle.of(context).style.merge(nameStyle),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout(maxWidth: math.max(0, size.width - 2 * (_margin + _padding)));
    final roomLines =
        textGrowth(context) <= 1 &&
            !name.didExceedMaxLines &&
            textHeight >= 3 * 12 * lineHeight
        ? 2
        : 1;
    name.dispose();
    return Container(
      margin: const EdgeInsets.all(_margin),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(11),
      ),
      // 글자 자리를 줄이지 않게 아래쪽 두께는 위에 겹쳐 칠한다.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        border: Border(
          bottom: BorderSide(color: blockEdgeColor(color), width: 3),
        ),
      ),
      child: Stack(
        children: [
          // 과목명이 길면 2줄까지 보인다.
          Padding(
            padding: const EdgeInsets.all(_padding),
            child: CourseBlockText(
              name: layout.course.courseName,
              nameMaxLines: roomLines == 2 ? 1 : 2,
              nameStyle: nameStyle,
              below: [
                Opacity(
                  opacity: 0.9,
                  child: Text(
                    layout.course.room,
                    maxLines: roomLines,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.36,
                      height: lineHeight,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 과목 블록 안의 글자: 과목명 아래에 [below](강의실·시각)를 한 줄씩 쌓는다.
///
/// 들어가는 줄 수를 세어, 과목명이 반쯤 잘린 줄 없이 보이게 한다. 휴대폰 글자를
/// 키우면 과목명이 더 여러 줄로 접히므로 세 줄까지 주고 자리가 없는 아래 줄은
/// 뺀다.
class CourseBlockText extends StatelessWidget {
  const CourseBlockText({
    super.key,
    required this.name,
    required this.nameMaxLines,
    required this.nameStyle,
    required this.below,
  });

  final String name;

  /// 보통 글자 크기일 때 과목명의 최대 줄 수.
  final int nameMaxLines;
  final TextStyle nameStyle;
  final List<Widget> below;

  @override
  Widget build(BuildContext context) {
    Widget column(int nameLines, List<Widget> below) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 짧은 시간대로 블록 높이가 아주 작을 때 Text가 고정 크기를 요구하면
        // RenderFlex가 넘친다 — Flexible로 감싸 남는 공간만큼만 쓰게 한다.
        Flexible(
          flex: nameLines,
          child: Text(
            name,
            maxLines: nameLines,
            overflow: TextOverflow.ellipsis,
            style: nameStyle,
          ),
        ),
        ...below,
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (textGrowth(context) <= 1) {
          final lineHeight = nameStyle.fontSize! * nameStyle.height!;
          final lines = constraints.maxHeight ~/ lineHeight;
          return column((lines - below.length).clamp(1, nameMaxLines), [
            for (final w in below)
              Flexible(
                flex: math.max(1, (lines - nameMaxLines) ~/ below.length),
                child: w,
              ),
          ]);
        }
        final lines = constraints.maxHeight ~/ blockLineHeight(context);
        return column(
          (lines - below.length).clamp(1, 3),
          below.take(math.max(0, lines - 1)).toList(),
        );
      },
    );
  }
}

/// 빈 셀을 탭했을 때 보여주는 점선 테두리 미리보기 블록(상태 10 단순화).
/// 드래그로 리사이즈하는 파란 핸들은 구현하지 않는다 — 탭 하나로 1시간
/// 미리보기를 만들고, 검색 결과에서 "시간표에 추가"를 눌러야 실제 블록으로
/// 확정된다.
class CourseBlockPreview extends StatelessWidget {
  const CourseBlockPreview({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TimetableColors.accent, width: 1.5),
        color: TimetableColors.accent.withValues(alpha: 0.12),
      ),
    );
  }
}

/// "시간표 만들기" 목록에서 고른 과목이 들어갈 자리를 보여 주는 회색 반투명
/// 블록(사용자 요청 2026-11-19). 아래에 이미 있는 과목이 비쳐 보여서 시간이
/// 겹치는지 바로 알 수 있다.
class CourseSlotPreview extends StatelessWidget {
  const CourseSlotPreview({
    super.key,
    required this.layout,
    this.conflict = false,
  });

  final CourseBlockLayout layout;

  /// 이미 담은 과목과 겹치면 true — 같은 회색으로 자리만 보여 주고 과목명은
  /// 쓰지 않는다(아래 과목 글자와 섞여 지저분해지지 않게, 사용자 요청
  /// 2026-11-26).
  final bool conflict;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('course-slot-preview-${layout.day.name}'),
      margin: const EdgeInsets.all(2),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFF8E939B).withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
      ),
      child: conflict
          ? null
          : CourseBlockText(
              name: layout.course.courseName,
              nameMaxLines: 2,
              below: const [],
              nameStyle: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.36,
                height: 1.4,
              ),
            ),
    );
  }
}
