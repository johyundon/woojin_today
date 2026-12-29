import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/pressable.dart';

/// 홈 맨 위의 "지금 할 일" 칸. 큰 문장 하나로 지금 무엇을 하면 되는지 알려 주고,
/// 오른쪽 버튼으로 바로 하게 한다.
class GuideBanner extends StatelessWidget {
  const GuideBanner({
    super.key,
    required this.field,
    required this.headline,
    this.tag,
    this.tagIcon,
    this.detail,
    this.buttonLabel,
    this.onTap,
    this.loading = false,
  });

  final UiField field;
  final String headline;

  /// 문장 위의 작은 글자("계절학기", "겨울방학"). 없으면 "지금 할 일".
  final String? tag;
  final IconData? tagIcon;
  final String? detail;
  final String? buttonLabel;
  final VoidCallback? onTap;

  /// 버튼 자리에 불러오는 중 표시를 보여 줄지.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final tagIcon = this.tagIcon;
    final detail = this.detail;
    final buttonLabel = this.buttonLabel;
    // 글자를 키웠거나 좁은 화면이면 버튼을 아래로 내려 문장이 잘게 끊기지 않게 한다.
    final buttonBelow =
        MediaQuery.textScalerOf(context).scale(16) > 18 ||
        MediaQuery.sizeOf(context).width < 350;
    final small = TextStyle(
      color: field.text,
      fontSize: 15,
      height: 1.4,
      letterSpacing: -0.3,
      fontWeight: FontWeight.w600,
    );
    final button = loading
        ? SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(color: field.text, strokeWidth: 3),
          )
        : buttonLabel == null
        ? null
        : Pressable(
            onTap: onTap ?? () {},
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                buttonLabel,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: identical(field, UiColors.fieldBlue)
                      ? UiColors.blueText
                      : UiColors.ink,
                  fontSize: 15,
                  height: 1.5,
                  letterSpacing: -0.4,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 15, 16, 15),
      decoration: thickBox(field, radius: 20, depth: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (tagIcon != null) ...[
                Icon(tagIcon, size: 18, color: field.text),
                const SizedBox(width: 5),
              ],
              Flexible(child: Text(tag ?? '지금 할 일', style: small)),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  headline,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: field.text,
                    fontSize: 23,
                    height: 1.3,
                    letterSpacing: -1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (button != null && !buttonBelow) ...[
                const SizedBox(width: 10),
                button,
              ],
            ],
          ),
          if (detail != null) ...[
            const SizedBox(height: 6),
            Text(
              detail,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: small,
            ),
          ],
          if (button != null && buttonBelow) ...[
            const SizedBox(height: 12),
            loading ? button : SizedBox(width: double.infinity, child: button),
          ],
        ],
      ),
    );
  }
}
