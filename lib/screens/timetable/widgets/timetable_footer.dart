import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/color_tile.dart';
import '../../../widgets/pressable.dart';
import '../services/class_reminder_planner.dart';

int footerDesign = 1;

class TimetableFooter extends StatelessWidget {
  const TimetableFooter({
    super.key,
    required this.semesterWord,
    this.credits,
    this.earned,
    this.required,
    this.reminderOn,
    required this.onReminder,
  });
  final String semesterWord;
  final String? credits;
  final int? earned;
  final int? required;
  final bool? reminderOn;
  final ValueChanged<bool> onReminder;

  String? get _left {
    final e = earned, r = required;
    if (e == null) return null;
    if (r == null) return '지금까지 $e학점 이수';
    return r > e ? '졸업까지 ${r - e}학점 남았어요' : '졸업 학점을 다 채웠어요';
  }

  Widget _switch(bool on) => SizedBox(
    width: 46,
    height: 28,
    child: FittedBox(
      child: Switch(
        value: on,
        onChanged: onReminder,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        activeThumbColor: Colors.white,
        activeTrackColor: UiColors.blue,
        inactiveThumbColor: Colors.white,
        inactiveTrackColor: const Color(0xFFB4BAC5),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    ),
  );

  static Widget _fit(Widget c) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: c,
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
    child: switch (footerDesign) {
      1 => _two(),
      2 => _line(),
      _ => _big(),
    },
  );

  Widget _two() {
    final on = reminderOn;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (credits != null)
            Expanded(
              flex: 11,
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
                decoration: BoxDecoration(
                  gradient: UiColors.yellowGradient,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _fit(
                      Text(
                        semesterWord,
                        style: tileLabelStyle.copyWith(fontSize: 13),
                      ),
                    ),
                    _fit(
                      Text(
                        '$credits학점',
                        style: tileTitleStyle.copyWith(fontSize: 24),
                      ),
                    ),
                    if (_left != null)
                      _fit(
                        Text(
                          _left!,
                          style: rowSubStyle.copyWith(
                            fontSize: 13,
                            color: onYellowSoft,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (credits != null && on != null) const SizedBox(width: 10),
          if (on != null)
            Expanded(
              flex: 9,
              child: MergeSemantics(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                  decoration: appCardBox(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _fit(
                        Text(
                          '수업 $classReminderLeadMinutes분 전 알림',
                          style: rowTitleStyle.copyWith(fontSize: 15),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _fit(
                              Text(on ? '켜짐' : '꺼짐', style: rowSubStyle),
                            ),
                          ),
                          _switch(on),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _line() {
    final on = reminderOn;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: credits == null
                ? const SizedBox()
                : _fit(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$semesterWord $credits학점',
                          style: rowTitleStyle.copyWith(fontSize: 18),
                        ),
                        if (_left != null)
                          Text(
                            _left!,
                            style: rowSubStyle.copyWith(fontSize: 13),
                          ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          if (on != null) ReminderPill(on: on, onChanged: onReminder),
        ],
      ),
    );
  }

  Widget _big() {
    final on = reminderOn;
    if (credits == null) return on == null ? const SizedBox.shrink() : _line();
    final e = earned, r = required;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 14, 16),
      decoration: BoxDecoration(
        gradient: UiColors.indigoGradient,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _fit(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$semesterWord $credits학점',
                        style: tileTitleStyle.copyWith(
                          color: Colors.white,
                          fontSize: 23,
                        ),
                      ),
                      if (_left != null)
                        Text(
                          _left!,
                          style: rowSubStyle.copyWith(color: onIndigoSoft),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (on != null)
                ReminderPill(on: on, onChanged: onReminder, onColor: true),
            ],
          ),
          if (e != null && r != null && r > 0) ...[
            const SizedBox(height: 11),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (e / r).clamp(0, 1),
                  minHeight: 8,
                  color: const Color(0xFFFFCD0A),
                  backgroundColor: const Color(0x40FFFFFF),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 누르면 수업 알림을 켜고 끄는 알약 버튼.
class ReminderPill extends StatelessWidget {
  const ReminderPill({
    super.key,
    required this.on,
    required this.onChanged,
    this.onColor = false,
  });
  final bool on;
  final bool onColor;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final color = on && !onColor ? Colors.white : UiColors.ink;
    return Semantics(
      button: true,
      toggled: on,
      child: Pressable(
        onTap: () => onChanged(!on),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 15, 10),
          decoration: BoxDecoration(
            color: onColor
                ? (on ? const Color(0xFFFFCD0A) : Colors.white)
                : on
                ? UiColors.ink
                : UiColors.card,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                on
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 5),
              Text(
                on ? '수업 알림 켜짐' : '수업 알림 켜기',
                style: rowTitleStyle.copyWith(fontSize: 14, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
