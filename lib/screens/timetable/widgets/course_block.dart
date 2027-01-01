import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../utils/text_scale.dart';
import '../../../utils/time_format.dart';
import '../../../widgets/pressable.dart';
import '../../campus_map/models/room_building.dart';
import '../course_name_breaks.dart';
import '../grid_layout.dart';
import '../timetable_colors.dart';

/// 그리드 위의 색깔 강의 블록 하나. 누르면 과목 상세가 열린다.
class CourseBlock extends StatelessWidget {
  const CourseBlock({
    super.key,
    required this.layout,
    required this.color,
    required this.onTap,
    this.removable = false,
  });

  final CourseBlockLayout layout;
  final Color color;
  final VoidCallback onTap;

  /// 오른쪽 위에 ×가 붙는지. 시각이 가려지지 않게 시작 시각만 적는다.
  final bool removable;

  /// 이 시간에 가는 강의실의 번호("공다A 411").
  String get _room => shortRoom(
    roomAtTime(
      layout.course.room,
      layout.course.rawSchedule,
      day: layout.day,
      startMinutes: layout.startMinutes,
      endMinutes: layout.endMinutes,
    ),
  );

  static const double _margin = 2;
  static const double _padding = 4;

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
    return Container(
      margin: const EdgeInsets.all(_margin),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.hardEdge,
      alignment: Alignment.topLeft,
      child: size.width > 200
          ? _wideText(context, size.height - 2 * _margin, textColor)
          : _narrowText(context, size, textColor),
    );
  }

  /// 태블릿처럼 칸이 넓을 때의 블록: 과목명, 시각과 강의실, 교수님.
  Widget _wideText(BuildContext context, double height, Color textColor) {
    final course = layout.course;
    final growth = textGrowth(context);
    final time = timeRange(layout.startMinutes, layout.endMinutes);
    final sub = TextStyle(
      color: textColor,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      height: 1.35,
    );
    Widget line(String text, TextStyle style) =>
        Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    final professor = course.professor.trim();
    return Padding(
      padding: EdgeInsets.fromLTRB(14, height < 56 * growth ? 3 : 6, 14, 0),
      // 아주 짧은 수업이면 넘친 줄은 잘라 보인다.
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            line(
              course.courseName,
              sub.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
                height: 1.3,
              ),
            ),
            line(_room.isEmpty ? time : '$time, $_room', sub),
            if (professor.isNotEmpty && height >= 70 * growth)
              line('$professor 교수님', sub),
          ],
        ),
      ),
    );
  }

  /// 휴대폰의 좁은 블록: 시각, 과목명, 강의실. 자리가 모자라면 글자를 조금
  /// 줄이고, 그래도 모자라면 시각부터 뺀다. 과목명은 되도록 낱말에서 줄을 바꾸고,
  /// 강의실은 찾아가는 데 꼭 필요한 호수를 남긴다.
  Widget _narrowText(BuildContext context, Size size, Color textColor) {
    final scaler = MediaQuery.textScalerOf(context);
    final width = math.max(0.0, size.width - 2 * (_margin + _padding));
    final height = math.max(0.0, size.height - 2 * (_margin + _padding));
    final base = DefaultTextStyle.of(context).style;
    TextStyle nameStyleOf(double fontSize, double lineHeight) => TextStyle(
      color: textColor,
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.36,
      height: lineHeight,
    );
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final result = painter.width;
      painter.dispose();
      return result;
    }

    final course = layout.course;
    final room = _room;
    final startStyle = TextStyle(
      color: textColor,
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.3,
      height: 1.25,
    );
    final timeHeight = scaler.scale(10.5) * 1.25;
    final start = shortTime(layout.startMinutes);
    final range = '$start~${shortTime(layout.endMinutes)}';
    // 시작과 끝이 양쪽 여백을 남기고 들어가게 글자를 조금 줄인다. 칸마다 크기가
    // 달라 보이지 않게 긴 시각("13:30~14:50")이 들어가는 크기를 함께 쓴다.
    final rangeStyles = [
      for (final (size, spacing) in [
        (10.5, -0.3),
        (10.5, -0.5),
        (10.0, -0.4),
        (10.0, -0.6),
        (9.5, -0.5),
      ])
        startStyle.copyWith(fontSize: size, letterSpacing: spacing),
    ];
    final fitting = rangeStyles.firstWhere(
      (style) => measure('13:30~14:50', style) <= width,
      orElse: () => rangeStyles.last,
    );
    final rangeStyle = !removable && measure(range, fitting) <= width
        ? fitting
        : null;
    final time = rangeStyle == null ? start : range;
    final timeStyle = rangeStyle ?? startStyle;
    final timeFits = measure(start, startStyle) <= width - (removable ? 9 : 0);

    final number = _roomNumber.firstMatch(room)?.group(0);
    final roomWords = [
      ...(number == null
              ? room
              : room.substring(0, room.length - number.length))
          .trim()
          .split(' '),
      ?number,
    ];
    List<String> roomLinesFor(TextStyle style, int maxLines) {
      if (room.isEmpty || maxLines <= 0) return const [];
      List<String>? wrap(double shrink, List<String> words) => _wrapWords(
        words,
        width,
        math.min(2, maxLines),
        (text) => measure(text, style) / shrink,
      );
      return wrap(1, room.split(' ')) ??
          wrap(1, roomWords) ??
          wrap(1.2, roomWords) ??
          [number ?? roomWords.last];
    }

    ({List<String> name, List<String> room, TextStyle style, bool time})?
    chosen;
    // 과목명이 다 들어가는 가장 큰 글자를 찾는다. 낱말에서 나누는 것이 먼저다.
    search:
    for (final splitLong in [false, true]) {
      for (final showTime in [if (timeFits) true, false]) {
        for (final fontSize in [12.0, 11.5, 11.0, 10.5]) {
          for (final lineHeight in [1.25, 1.15]) {
            final style = nameStyleOf(fontSize, lineHeight);
            final name = wrapCourseName(
              course.courseName,
              width,
              (text) => measure(text, style),
              splitLong: splitLong,
            );
            if (name == null) continue;
            final roomLines = roomLinesFor(style, 2);
            // 글자 한 줄의 높이는 정수로 그려진다.
            final line = (scaler.scale(fontSize) * lineHeight).roundToDouble();
            final need =
                (name.length + roomLines.length) * line +
                (showTime ? timeHeight : 0);
            if (need > height + 0.5) continue;
            chosen = (
              name: name,
              room: roomLines,
              style: style,
              time: showTime,
            );
            break search;
          }
        }
      }
    }

    // 다 넣을 수 없으면(50분 수업의 긴 이름) 들어가는 줄까지만 보여 준다.
    var ellipsis = false;
    if (chosen == null) {
      final style = nameStyleOf(10.5, 1.15);
      final line = (scaler.scale(10.5) * 1.15).roundToDouble();
      final lines = math.max(1, ((height + 0.5) / line).floor());
      final all =
          wrapCourseName(
            course.courseName,
            width,
            (text) => measure(text, style),
            splitLong: true,
          ) ??
          [course.courseName];
      final nameLines = math.min(
        all.length,
        room.isEmpty ? lines : math.max(1, lines - 1),
      );
      ellipsis = nameLines < all.length;
      chosen = (
        name: all.sublist(0, nameLines),
        room: roomLinesFor(style, lines - nameLines),
        style: style,
        time: false,
      );
    }

    final style = chosen.style;
    final lineHeight = scaler.scale(style.fontSize!) * style.height!;
    return Padding(
      padding: const EdgeInsets.all(_padding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (chosen.time)
            Semantics(
              label: timeRange(layout.startMinutes, layout.endMinutes),
              excludeSemantics: true,
              child: Text(time, maxLines: 1, softWrap: false, style: timeStyle),
            ),
          Flexible(
            child: Text(
              '${chosen.name.join('\n')}${ellipsis ? '…' : ''}',
              semanticsLabel: course.courseName,
              maxLines: chosen.name.length,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (chosen.room.isNotEmpty)
            // 건물 이름이 칸보다 조금 길면("사회과학관") 살짝 줄여 다 보여 준다.
            Semantics(
              label: room,
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final line in chosen.room)
                    SizedBox(
                      width: width,
                      height: lineHeight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          line,
                          maxLines: 1,
                          style: style.copyWith(fontWeight: FontWeight.w600),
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

  /// 강의실 글자 끝의 호수("공대 다동 502"의 "502").
  static final _roomNumber = RegExp(r'[A-Za-z]?\d[\dA-Za-z-]*$');

  /// [words]를 [maxLines]줄 안에 낱말 단위로 나눈다. 한 낱말이 한 줄보다 길거나
  /// 줄이 모자라면 null.
  static List<String>? _wrapWords(
    List<String> words,
    double width,
    int maxLines,
    double Function(String) measure,
  ) {
    final lines = <String>[];
    for (final word in words) {
      if (word.isEmpty) continue;
      final joined = lines.isEmpty ? word : '${lines.last} $word';
      if (lines.isNotEmpty && measure(joined) <= width) {
        lines.last = joined;
      } else if (measure(word) <= width) {
        lines.add(word);
      } else {
        return null;
      }
    }
    return lines.isEmpty || lines.length > maxLines ? null : lines;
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
