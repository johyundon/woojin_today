import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/pressable.dart';

/// 시간표 맨 아래의 얇은 학점 한 줄. 누르면 졸업 학점 화면이 열린다.
class TimetableFooter extends StatelessWidget {
  const TimetableFooter({
    super.key,
    this.semesterCredits,
    this.earned,
    this.required,
    this.onTap,
  });

  /// "이번 학기 18학점". 담은 과목이 없으면 null.
  final String? semesterCredits;

  /// 지금까지 이수한 학점과 졸업 기준 학점. 못 받았으면 null.
  final int? earned;
  final int? required;
  final VoidCallback? onTap;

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
    final semester = semesterCredits;
    final graduation = _graduationText;
    final onTap = this.onTap;
    if (semester == null && graduation == null) return const SizedBox.shrink();
    final row = Container(
      color: Colors.transparent,
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.fromLTRB(18, 0, 10, 0),
      child: Row(
        children: [
          if (semester != null) ...[
            Text(
              semester,
              maxLines: 1,
              style: rowTitleStyle.copyWith(fontSize: 15),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                graduation ?? '졸업 학점 보기',
                maxLines: 1,
                style: rowSubStyle.copyWith(fontSize: 14),
              ),
            ),
          ),
          if (onTap != null)
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: UiColors.sub,
            ),
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      hint: '졸업 학점 자세히 보기',
      child: Pressable(
        key: const ValueKey('timetable-credits'),
        onTap: onTap,
        child: row,
      ),
    );
  }
}
