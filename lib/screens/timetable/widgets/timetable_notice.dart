import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/mascot_sticker.dart';
import '../../../widgets/pressable.dart';

/// 시간표 자리 가운데에 우진이와 함께 띄우는 안내(비어 있음, 못 불러옴, 쉬는 날).
class TimetableNotice extends StatelessWidget {
  const TimetableNotice({
    super.key,
    required this.title,
    this.detail,
    this.loading = false,
    this.buttonLabel,
    this.buttonKey,
    this.onTap,
    this.secondLabel,
    this.secondKey,
    this.onSecondTap,
  });

  final String title;
  final String? detail;
  final bool loading;

  /// 파란 버튼. null이면 없다.
  final String? buttonLabel;
  final Key? buttonKey;
  final VoidCallback? onTap;

  /// 그 옆의 흰 버튼. null이면 없다.
  final String? secondLabel;
  final Key? secondKey;
  final VoidCallback? onSecondTap;

  @override
  Widget build(BuildContext context) {
    final detail = this.detail;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MascotFigure(
            height: MediaQuery.sizeOf(context).height < 700 ? 84 : 128,
          ),
          const SizedBox(height: 18),
          // 낱말이 줄 끝에서 갈리지 않게 한 줄에 맞춰 줄인다.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(title, style: cardTitleStyle),
          ),
          if (detail != null) ...[
            const SizedBox(height: 4),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: rowSubStyle.copyWith(fontSize: 15),
            ),
          ],
          if (loading)
            const Padding(
              padding: EdgeInsets.only(top: 18),
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: UiColors.blue,
                ),
              ),
            ),
          if (buttonLabel case final label?)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _button(label, buttonKey, onTap, filled: true),
                  if (secondLabel case final second?)
                    _button(second, secondKey, onSecondTap, filled: false),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _button(
    String label,
    Key? key,
    VoidCallback? onTap, {
    required bool filled,
  }) => Pressable(
    key: key,
    onTap: onTap,
    child: Container(
      padding: filled
          ? const EdgeInsets.fromLTRB(24, 14, 24, 11)
          : const EdgeInsets.fromLTRB(20, 12, 20, 11),
      decoration: filled ? thickBox(UiColors.fieldBlue) : thickOutlineBox(),
      child: Text(
        label,
        style: TextStyle(
          color: filled ? Colors.white : UiColors.ink,
          fontSize: 16,
          height: 1.3,
          letterSpacing: -0.3,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
