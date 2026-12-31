import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/primary_button.dart';
import '../../../widgets/word_text.dart';
import '../services/class_reminder_planner.dart';
import '../timetable_colors.dart';

/// 시간표 맨 위 종 버튼을 누르면 뜨는 수업 알림 창. 언제 울리는지 알려 주고
/// 여기서 켜고 끈다. [refresh]가 울릴 때마다 지금 상태로 다시 그린다.
Future<void> showClassReminderSheet(
  BuildContext context, {
  required Listenable refresh,
  required ClassReminderSheetState Function() state,
  required ValueChanged<bool> onChanged,
  required VoidCallback onOpenSettings,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  barrierColor: TimetableColors.barrier,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
  ),
  builder: (_) => ListenableBuilder(
    listenable: refresh,
    builder: (_, _) => _ClassReminderSheet(
      state: state(),
      onChanged: onChanged,
      onOpenSettings: onOpenSettings,
    ),
  ),
);

/// 창에 보여 줄 지금 상태.
typedef ClassReminderSheetState = ({bool on, bool blocked, String detail});

class _ClassReminderSheet extends StatelessWidget {
  const _ClassReminderSheet({
    required this.state,
    required this.onChanged,
    required this.onOpenSettings,
  });

  final ClassReminderSheetState state;
  final ValueChanged<bool> onChanged;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final on = state.on;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('수업 알림', style: tabTitleStyle),
            const SizedBox(height: 16),
            MergeSemantics(
              child: Pressable(
                onTap: () => onChanged(!on),
                pressedScale: 0.98,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
                  decoration: appCardBox(),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const WordText(
                              '수업 $classReminderLeadMinutes분 전에 알려드려요',
                              style: rowTitleStyle,
                            ),
                            const SizedBox(height: 2),
                            WordText(state.detail, style: rowSubStyle),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Switch(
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
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: state.blocked ? '설정 열기' : '닫기',
              enabled: true,
              onPressed: state.blocked
                  ? onOpenSettings
                  : () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
