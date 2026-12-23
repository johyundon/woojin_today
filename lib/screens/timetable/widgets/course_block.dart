import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';
import '../grid_layout.dart';
import '../timetable_colors.dart';

/// 그리드 위의 색깔 강의 블록 하나. 누르면 과목 상세가 열린다.
class CourseBlock extends StatelessWidget {
  const CourseBlock({super.key, required this.layout, required this.onTap});

  final CourseBlockLayout layout;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = colorForCourseKey(layout.course.key);
    final textColor = textColorOnBlock(color);
    return Pressable(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(
          children: [
            // 과목명이 길면 2줄까지 보인다.
            Padding(
              padding: const EdgeInsets.all(5),
              child: CourseBlockText(
                name: layout.course.courseName,
                nameMaxLines: 2,
                nameStyle: TextStyle(
                  color: textColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.36,
                  height: 1.4,
                ),
                below: [
                  Opacity(
                    opacity: 0.9,
                    child: Text(
                      layout.course.room,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.36,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 과목 블록 안의 글자: 과목명 아래에 [below](강의실·시각)를 한 줄씩 쌓는다.
///
/// 보통 글자 크기에서는 줄마다 높이를 똑같이 나눠 쓴다. 휴대폰 글자를 키우면
/// 과목명이 더 여러 줄로 접혀 반쯤 잘리므로, 들어가는 줄 수를 세어 과목명에
/// 세 줄까지 주고 자리가 없는 아래 줄은 뺀다.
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

    if (textGrowth(context) <= 1) {
      return column(nameMaxLines, [for (final w in below) Flexible(child: w)]);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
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
        borderRadius: BorderRadius.circular(8),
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
        borderRadius: BorderRadius.circular(8),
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
                fontWeight: FontWeight.w800,
                letterSpacing: -0.36,
                height: 1.4,
              ),
            ),
    );
  }
}
