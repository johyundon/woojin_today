import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/time_format.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/field_row.dart';
import '../../../widgets/primary_button.dart';
import '../../../widgets/pressable.dart';
import '../../campus_map/models/campus_building.dart';
import '../../campus_map/services/campus_route_service.dart';
import 'class_text.dart';

/// 이수구분 줄임말을 새내기도 알 수 있게 풀어 쓴 설명. 모르는 구분이면 null.
({String title, String meaning})? courseTypeMeaning(String courseType) {
  final type = courseType.trim();
  return switch (type) {
    '전필' || '전공필수' => (
      title: '전필 과목이에요',
      meaning: '전공필수를 줄인 말이에요. 우리 과 학생이면 꼭 들어야 해요.',
    ),
    '전선' ||
    '전공선택' => (title: '전선 과목이에요', meaning: '전공선택을 줄인 말이에요. 전공 중에서 골라 들어요.'),
    '교필' || '교양필수' => (
      title: '교필 과목이에요',
      meaning: '교양필수를 줄인 말이에요. 졸업하려면 꼭 들어야 하는 교양이에요.',
    ),
    '교선' ||
    '교양선택' => (title: '교선 과목이에요', meaning: '교양선택을 줄인 말이에요. 교양 중에서 골라 들어요.'),
    _ => null,
  };
}

/// "인문학관 301", "공다A 411"의 층. 세 자리 번호로 끝날 때만 안다.
String? floorOf(String room) {
  final match = RegExp(r'(?:^|[\s가-힣])[A-Za-z]?([1-9])\d\d$').firstMatch(room);
  return match == null ? null : '${match.group(1)}층';
}

/// 홈의 수업을 누르면 뜨는 창. 어디서, 언제, 어떤 수업인지 쉬운 말로 알려 준다.
Future<void> showClassSheet(
  BuildContext context, {
  required TodayClass item,
  required String room,
  required int nowMinutes,
  required VoidCallback onDirectionsTap,
  required VoidCallback onTimetableTap,
  required VoidCallback onSyllabusTap,
  CampusBuilding? origin,
  CampusBuilding? destination,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: UiColors.card,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
  ),
  builder: (sheetContext) {
    void go(VoidCallback open) {
      Navigator.of(sheetContext).pop();
      open();
    }

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
      ),
      child: _ClassSheet(
        item: item,
        room: room,
        nowMinutes: nowMinutes,
        origin: origin,
        destination: destination,
        onDirections: () => go(onDirectionsTap),
        onTimetable: () => go(onTimetableTap),
        onSyllabus: () => go(onSyllabusTap),
      ),
    );
  },
);

class _ClassSheet extends StatefulWidget {
  const _ClassSheet({
    required this.item,
    required this.room,
    required this.nowMinutes,
    required this.origin,
    required this.destination,
    required this.onDirections,
    required this.onTimetable,
    required this.onSyllabus,
  });

  final TodayClass item;
  final String room;
  final int nowMinutes;
  final CampusBuilding? origin;
  final CampusBuilding? destination;
  final VoidCallback onDirections;
  final VoidCallback onTimetable;
  final VoidCallback onSyllabus;

  @override
  State<_ClassSheet> createState() => _ClassSheetState();
}

class _ClassSheetState extends State<_ClassSheet> {
  CampusRoute? _route;

  @override
  void initState() {
    super.initState();
    campusRouteBetween(widget.origin, widget.destination).then((route) {
      if (mounted && route != null) setState(() => _route = route);
    });
  }

  @override
  Widget build(BuildContext context) {
    final slot = widget.item.slot;
    final now = widget.nowMinutes;
    final course = widget.item.course;
    final professor = course.professor.trim();
    final kind = courseTypeMeaning(course.courseType);
    final walk = _route?.walkMinutes;
    final status = now >= slot.endMinutes
        ? '끝난 수업'
        : now >= slot.startMinutes
        ? '지금 수업 중'
        : '${durationLabel(slot.startMinutes - now)} 뒤 시작';
    final floor = floorOf(widget.room);
    final placeNote = [
      // "공다A 411"처럼 줄여 적힌 강의실은 건물 이름을 함께 알려 준다.
      if (roomNeedsBuilding(widget.room, widget.destination)) ...[
        if (floor != null)
          '${widget.destination!.name} $floor에 있어요'
        else
          '${widget.destination!.name}에 있어요',
      ] else if (floor != null)
        '$floor에 있어요',
      if (walk != null) '앞 수업에서 걸어서 $walk분',
    ].join(', ');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 화면이 작으면 설명만 밀어 보고, 단추는 늘 아래에 보인다.
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      status,
                      style: rowTitleStyle.copyWith(color: UiColors.blueText),
                    ),
                    Text(course.courseName, style: headlineStyle),
                    const SizedBox(height: 10),
                    _line(
                      UiColors.fieldBlue,
                      Icons.place_rounded,
                      widget.room.isEmpty ? '강의실 정보가 없어요' : widget.room,
                      placeNote,
                    ),
                    _line(
                      UiColors.orange,
                      Icons.schedule_rounded,
                      '${formatMinutesAsTime(slot.startMinutes)}부터 '
                          '${formatMinutesAsTime(slot.endMinutes)}까지',
                      '${durationLabel(slot.endMinutes - slot.startMinutes)} 수업이에요',
                    ),
                    if (kind != null)
                      _line(
                        UiColors.purple,
                        Icons.school_rounded,
                        kind.title,
                        kind.meaning,
                      ),
                    if (professor.isNotEmpty)
                      _line(
                        UiColors.dark,
                        Icons.person_rounded,
                        '$professor 교수님',
                        '',
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: '길찾기',
              enabled: true,
              onPressed: widget.onDirections,
            ),
            Row(
              children: [
                _more('강의계획서', widget.onSyllabus),
                _more('시간표에서 보기', widget.onTimetable),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _more(String label, VoidCallback onTap) => Expanded(
    child: Pressable(
      onTap: onTap,
      child: Container(
        color: Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 14),
        alignment: Alignment.center,
        child: Text(label, style: rowTitleStyle.copyWith(color: UiColors.sub)),
      ),
    ),
  );

  Widget _line(UiField field, IconData icon, String title, String note) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: UiColors.line, width: 1.5)),
        ),
        child: Row(
          crossAxisAlignment: note.isEmpty
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            FieldBubble.icon(field: field, icon: icon),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: rowTitleStyle),
                  if (note.isNotEmpty) Text(note, style: rowSubStyle),
                ],
              ),
            ),
          ],
        ),
      );
}
