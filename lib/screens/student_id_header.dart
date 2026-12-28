import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../widgets/mascot_sticker.dart';
import '../widgets/pressable.dart';
import '../widgets/sky.dart';

// 학번 찾기 입력 화면(student_id_find_screen.dart)과 결과 화면
// (student_id_result_screen.dart)이 함께 쓰는 부품.

/// 오류 안내 글자색(v7 디자인 07의 빨강).
const studentIdErrorRed = Color(0xFFCC272E);

/// 하늘 위에 뜨는 흰 카드(입력 칸·결과를 담는다).
BoxDecoration get studentIdCardDecoration => skyGlass(solid: true, radius: 28);

/// 뒤로가기 버튼 + 큰 제목 + 마스코트. 글자를 키우면 그만큼 길어진다.
class StudentIdHeader extends StatelessWidget {
  const StudentIdHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            right: 8,
            bottom: 0,
            child: IgnorePointer(child: MascotSticker(width: 128)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkyRoundButton(
                  label: '뒤로',
                  onTap: () => Navigator.of(context).pop(),
                ),
                const SizedBox(height: 26),
                Padding(
                  padding: const EdgeInsets.only(left: 8, right: 130),
                  // 글자를 키운 휴대폰에서도 줄 나눔을 지키게, 넘치면 줄인다.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title, style: skyHeadlineStyle),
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

/// 큰 파란 버튼(높이 60, 글자 + 화살표). [looksEnabled]가 false면 회색으로
/// 보이지만, [onPressed]가 있으면 여전히 눌린다(입력 확인 알림을 띄우기 위해).
class StudentIdBlueButton extends StatelessWidget {
  const StudentIdBlueButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.looksEnabled = true,
    this.showArrow = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool looksEnabled;
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    final foreground = looksEnabled ? Colors.white : AppColors.textMuted;
    return Pressable.effect(
      enabled: onPressed != null,
      pressedScale: 0.96,
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: looksEnabled
              ? const [
                  BoxShadow(
                    color: Color(0x240A78E6),
                    offset: Offset(0, 4),
                    blurRadius: 12,
                  ),
                ]
              : null,
        ),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: looksEnabled
                ? AppColors.blue
                : AppColors.fillDisabled,
            disabledBackgroundColor: looksEnabled
                ? AppColors.blue
                : AppColors.fillDisabled,
            foregroundColor: foreground,
            disabledForegroundColor: foreground,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 17,
                  height: 1.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (showArrow) ...[
                const SizedBox(width: 6),
                const Icon(Icons.arrow_forward_rounded, size: 17),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
