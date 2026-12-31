import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/pressable.dart';
import '../services/class_reminder_planner.dart';

/// 시간표 맨 아래 줄(2026-12-31 사용자 요청으로 회색 칸을 없앰). 왼쪽은 학점이고
/// 누르면 졸업 학점 화면이 열린다. 오른쪽은 수업 알림 스위치다.
class TimetableFooter extends StatelessWidget {
  const TimetableFooter({
    super.key,
    this.semesterCredits,
    this.earned,
    this.required,
    this.onCreditsTap,
    this.reminderOn,
    this.reminderStatus = '',
    required this.onReminderChanged,
  });

  /// "이번 학기 18학점". 담은 과목이 없으면 null.
  final String? semesterCredits;

  /// 지금까지 이수한 학점과 졸업 기준 학점. 못 받았으면 null.
  final int? earned;
  final int? required;
  final VoidCallback? onCreditsTap;

  /// 수업 알림이 켜져 있는지. null이면(이번 학기가 아니면) 스위치를 숨긴다.
  final bool? reminderOn;

  /// 알림 이름 아래에 적는 지금 상태("켜짐", "꺼짐" 등).
  final String reminderStatus;
  final ValueChanged<bool> onReminderChanged;

  String? get _graduationText {
    final earned = this.earned;
    final required = this.required;
    if (earned == null) return null;
    if (required == null) return '지금까지 $earned학점 들었어요';
    return required > earned
        ? '졸업까지 ${required - earned}학점 남았어요'
        : '졸업에 필요한 학점을 다 채웠어요';
  }

  @override
  Widget build(BuildContext context) {
    final lines = [?semesterCredits, ?_graduationText];
    final on = reminderOn;
    if (lines.isEmpty && on == null) return const SizedBox.shrink();
    final credits = lines.isEmpty
        ? null
        : _Credits(lines: lines, onTap: onCreditsTap);
    final reminder = on == null
        ? null
        : _Reminder(
            on: on,
            status: reminderStatus,
            onChanged: onReminderChanged,
          );
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 10, 0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 작은 폰이나 큰 글씨에서는 학점 한 줄, 알림 한 줄로 나눈다.
          final narrow = constraints.maxWidth < 316 * textGrowth(context);
          if (narrow && credits != null && reminder != null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Credits(lines: lines, onTap: onCreditsTap, compact: true),
                _Reminder(
                  on: on!,
                  status: reminderStatus,
                  onChanged: onReminderChanged,
                  compact: true,
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: credits ?? const SizedBox.shrink()),
              if (reminder != null) ...[
                const SizedBox(width: 8),
                // 학점이 없으면 스위치 줄이 전체 너비를 쓴다.
                if (credits == null)
                  Expanded(flex: 1000, child: reminder)
                else
                  reminder,
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Credits extends StatelessWidget {
  const _Credits({required this.lines, this.onTap, this.compact = false});

  final List<String> lines;
  final VoidCallback? onTap;

  /// 두 글을 위아래 대신 한 줄에 적는다.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 40 : 48),
      child: Align(
        alignment: Alignment.centerLeft,
        heightFactor: 1,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Flex(
            direction: compact ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: compact
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    lines.first,
                    style: rowTitleStyle.copyWith(
                      fontSize: lines.length > 1 ? 17 : 15,
                    ),
                  ),
                  if (onTap != null)
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 19,
                      color: UiColors.sub,
                    ),
                ],
              ),
              if (compact) const SizedBox(width: 4),
              for (final line in lines.skip(1))
                Text(line, style: rowSubStyle.copyWith(fontSize: 13)),
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      hint: '졸업 학점 자세히 보기',
      child: Pressable(
        key: const ValueKey('timetable-credits'),
        onTap: onTap,
        child: content,
      ),
    );
  }
}

class _Reminder extends StatelessWidget {
  const _Reminder({
    required this.on,
    required this.status,
    required this.onChanged,
    this.compact = false,
  });

  /// 이름과 상태를 위아래 대신 한 줄에 적는다.
  final bool compact;
  final bool on;
  final String status;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    // 스위치뿐 아니라 글자를 눌러도 켜고 끌 수 있다.
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () => onChanged(!on),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: compact ? 40 : 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Flex(
                    direction: compact ? Axis.horizontal : Axis.vertical,
                    crossAxisAlignment: compact
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '수업 $classReminderLeadMinutes분 전 알림',
                        maxLines: 1,
                        style: rowTitleStyle.copyWith(fontSize: 14),
                      ),
                      if (compact) const SizedBox(width: 8),
                      Text(
                        status,
                        maxLines: 1,
                        style: rowSubStyle.copyWith(
                          fontSize: 13,
                          color: on ? UiColors.blueText : UiColors.sub,
                          fontWeight: on ? FontWeight.w700 : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // 머티리얼 Switch(52x32)를 조금 줄여 쓴다.
              SizedBox(
                width: 48,
                height: 30,
                child: FittedBox(
                  child: Switch(
                    value: on,
                    onChanged: onChanged,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    activeThumbColor: Colors.white,
                    activeTrackColor: UiColors.blue,
                    inactiveThumbColor: Colors.white,
                    inactiveTrackColor: const Color(0xFFB4BAC5),
                    trackOutlineColor: const WidgetStatePropertyAll(
                      Colors.transparent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
