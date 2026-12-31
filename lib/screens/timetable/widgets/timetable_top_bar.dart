import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/field_row.dart';

/// 시간표 상단 두 줄. 첫 줄은 큰 제목, 학기 칩, 연필(과목 추가),
/// 햄버거 메뉴이고, 둘째 줄은 "한 주/오늘" 전환과 오늘 수업 안내다.
class TimetableTopBar extends StatelessWidget {
  const TimetableTopBar({
    super.key,
    required this.semesterLabel,
    required this.semesterKey,
    required this.onSemesterTap,
    required this.onMoreTap,
    this.onEditTap,
    this.todayOnly = false,
    this.onTodayOnlyChanged,
    this.message,
    this.reminderOn,
    this.onReminderTap,
  });

  /// 수업 알림이 켜져 있는지. null이면(이번 학기가 아니면) 종 버튼을 숨긴다.
  final bool? reminderOn;
  final VoidCallback? onReminderTap;

  final String semesterLabel;

  /// 학기 메뉴 위치 계산용 — 학기 칩을 기준점으로 쓴다.
  final GlobalKey semesterKey;
  final VoidCallback onSemesterTap;
  final VoidCallback onMoreTap;

  /// 연필 버튼(과목 추가 창 열기). null이면 연필을 숨긴다(시안: 시간표가 비어
  /// 있을 때는 "시간표 만들기" 버튼이 대신한다).
  final VoidCallback? onEditTap;

  /// "오늘" 보기인지.
  final bool todayOnly;

  /// "한 주/오늘"을 바꿨을 때. null이면 전환 버튼을 숨긴다.
  final ValueChanged<bool>? onTodayOnlyChanged;

  /// 전환 버튼 옆 안내("다음 수업은 오후 1시 30분이에요"). null이면 없다.
  final String? message;

  @override
  Widget build(BuildContext context) {
    final onEdit = onEditTap;
    final onTodayOnly = onTodayOnlyChanged;
    final message = this.message;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(width: 10),
              const Text('시간표', style: tabTitleStyle),
              const SizedBox(width: 10),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Pressable(
                        key: semesterKey,
                        onTap: onSemesterTap,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                          decoration: BoxDecoration(
                            color: UiColors.card,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                // 자리가 좁으면 글자를 줄이기 전에 "26년 2학기"로 적는다.
                                box.maxWidth < 122 * textGrowth(context)
                                    ? semesterLabel.replaceFirst('20', '')
                                    : semesterLabel,
                                style: const TextStyle(
                                  color: UiColors.ink,
                                  fontSize: 13,
                                  height: 1.35,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(
                                Icons.expand_more_rounded,
                                size: 17,
                                color: UiColors.ink,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              // 홈의 종(공지)과 헷갈리지 않게, 꺼지면 빗금 친 종, 켜지면 울리는 색
              // 종으로 보여 준다.
              if (reminderOn case final on?)
                Semantics(
                  button: true,
                  label: on ? '수업 알림 켜짐' : '수업 알림 꺼짐',
                  child: Pressable.icon(
                    key: const ValueKey('timetable-reminder'),
                    onTap: onReminderTap,
                    child: _LabeledIcon(
                      label: '알림',
                      color: on ? UiColors.blueText : UiColors.ink,
                      icon: Icon(
                        on
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_off_outlined,
                        size: 23,
                        color: on ? UiColors.blue : UiColors.ink,
                      ),
                    ),
                  ),
                ),
              if (onEdit != null)
                Semantics(
                  button: true,
                  label: '시간표 만들기',
                  child: Pressable.icon(
                    key: const ValueKey('timetable-edit'),
                    onTap: onEdit,
                    child: _LabeledIcon(
                      label: '만들기',
                      // Material Symbols "edit_square"(네모는 테두리만, 연필은
                      // 칠함). Flutter 기본 Icons.edit_square는 네모 안이 검게 칠해진
                      // 옛 모양이라 쓰지 않는다(2026-11-16).
                      icon: SvgPicture.string(
                        _editSquareSvg,
                        width: 21,
                        height: 21,
                        colorFilter: const ColorFilter.mode(
                          UiColors.ink,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  ),
                ),
              Semantics(
                button: true,
                label: '저장한 시간표',
                child: Pressable.icon(
                  key: const ValueKey('timetable-more'),
                  onTap: onMoreTap,
                  child: const _LabeledIcon(
                    label: '저장 목록',
                    // ⋮ 대신 햄버거(줄 세 개) 아이콘(사용자 요청, 2026-11-16).
                    icon: Icon(
                      Icons.menu_rounded,
                      size: 23,
                      color: UiColors.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (onTodayOnly != null || message != null)
            Padding(
              // 전환 버튼이 없으면 안내를 제목과 나란히 맞춘다.
              padding: EdgeInsets.fromLTRB(
                onTodayOnly == null ? 10 : 0,
                6,
                10,
                0,
              ),
              child: Row(
                children: [
                  if (onTodayOnly != null) ...[
                    _WeekTodaySwitch(
                      todayOnly: todayOnly,
                      onChanged: onTodayOnly,
                    ),
                    const SizedBox(width: 12),
                  ],
                  if (message != null)
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            // 좁으면 글자를 줄이지 않고 두 줄로 적는다.
                            box.maxWidth < 185 * textGrowth(context)
                                ? message.replaceFirst('수업은 ', '수업은\n')
                                : message,
                            style: const TextStyle(
                              color: UiColors.ink,
                              fontSize: 15,
                              height: 1.3,
                              letterSpacing: -0.4,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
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

/// 그림만으로는 무엇을 하는지 알기 어려워 아래에 짧은 이름을 붙인 버튼.
class _LabeledIcon extends StatelessWidget {
  const _LabeledIcon({
    required this.label,
    required this.icon,
    this.color = UiColors.ink,
  });

  final String label;
  final Widget icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 43,
        height: 44,
        color: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(height: 25, child: Center(child: icon)),
            SizedBox(
              height: 15,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    height: 1.3,
                    letterSpacing: -0.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "한 주 | 오늘" 전환 버튼.
class _WeekTodaySwitch extends StatelessWidget {
  const _WeekTodaySwitch({required this.todayOnly, required this.onChanged});

  final bool todayOnly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (label, value) in [('한 주', false), ('오늘', true)]) ...[
          if (value) const SizedBox(width: 6),
          PillButton(
            label: label,
            selected: value == todayOnly,
            onTap: () => onChanged(value),
          ),
        ],
      ],
    );
  }
}

/// ⋮ 메뉴에서 고를 수 있는 일.
enum TimetableMoreAction { loadMine, autoFill, save, savedList }

/// ⋮ 메뉴 시트. 예전 상단에 흩어져 있던 "내 시간표 불러오기"·"자동 생성"·
/// "저장"·"저장한 시간표"를 한곳에 모았다. 고른 일을 돌려주고, 닫으면 null.
Future<TimetableMoreAction?> showTimetableMoreSheet(
  BuildContext context, {
  required bool showLoadMine,
  required int savedCount,
}) {
  Widget item(
    BuildContext sheetContext,
    TimetableMoreAction action,
    IconData icon,
    String label,
  ) {
    return Pressable(
      onTap: () => Navigator.of(sheetContext).pop(action),
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        color: Colors.transparent,
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.textStrong),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textStrong,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  return showModalBottomSheet<TimetableMoreAction>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showLoadMine)
              item(
                sheetContext,
                TimetableMoreAction.loadMine,
                Icons.download_rounded,
                '내 시간표 불러오기',
              ),
            item(
              sheetContext,
              TimetableMoreAction.autoFill,
              Icons.auto_awesome_rounded,
              '자동 생성',
            ),
            item(
              sheetContext,
              TimetableMoreAction.save,
              Icons.bookmark_add_outlined,
              '저장',
            ),
            item(
              sheetContext,
              TimetableMoreAction.savedList,
              Icons.folder_open_rounded,
              savedCount > 0 ? '저장한 시간표 ($savedCount)' : '저장한 시간표',
            ),
          ],
        ),
      ),
    ),
  );
}

/// Material Symbols "edit_square"(채움, 굵기 400). 네모 테두리 + 칠한 연필.
const String _editSquareSvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 -960 960 960">'
    '<path d="M200-120q-33 0-56.5-23.5T120-200v-560q0-33 23.5-56.5T200-840h357'
    'l-80 80H200v560h560v-278l80-80v358q0 33-23.5 56.5T760-120H200Zm280-360Z'
    'M360-360v-170l367-367q12-12 27-18t30-6q16 0 30.5 6t26.5 18l56 57q11 12 17 '
    '26.5t6 29.5q0 15-5.5 29.5T897-728L530-360H360Z"/></svg>';
