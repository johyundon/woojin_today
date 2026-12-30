import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/mascot_sticker.dart';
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
    this.progress,
    this.buttonLabel,
    this.buttonIcon,
    this.onTap,
    this.loading = false,
    this.mascot = false,
  });

  final UiField field;
  final String headline;

  /// 문장 위의 작은 글자("계절학기", "겨울방학"). 없으면 "지금 할 일".
  final String? tag;
  final IconData? tagIcon;
  final String? detail;

  /// 문장 아래 막대에 노랗게 채울 만큼(0~1). 없으면 막대를 그리지 않는다.
  final double? progress;
  final String? buttonLabel;
  final IconData? buttonIcon;
  final VoidCallback? onTap;

  /// 버튼 자리에 불러오는 중 표시를 보여 줄지.
  final bool loading;

  /// 오른쪽에 우진이를 세울지. 버튼은 문장 아래로 내려간다.
  final bool mascot;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 350;
    final tagIcon = this.tagIcon;
    final detail = this.detail;
    final buttonLabel = this.buttonLabel;
    // 글자를 키웠거나 좁은 화면이면 버튼을 아래로 내려 문장이 잘게 끊기지 않게 한다.
    final buttonBelow =
        mascot || MediaQuery.textScalerOf(context).scale(16) > 18 || narrow;
    final small = TextStyle(
      color: field.text,
      fontSize: 15,
      height: 1.4,
      letterSpacing: -0.3,
      fontWeight: FontWeight.w600,
    );
    final buttonColor = identical(field, UiColors.fieldBlue)
        ? UiColors.blueText
        : UiColors.ink;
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: thickBox(
                const UiField(Colors.white, UiColors.ink, UiColors.outline),
                depth: 3,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (buttonIcon case final icon?) ...[
                    Icon(icon, size: 18, color: buttonColor),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      buttonLabel,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: buttonColor,
                        fontSize: 15,
                        height: 1.4,
                        letterSpacing: -0.4,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
    final title = Text(
      headline,
      maxLines: 4,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: field.text,
        fontSize: 24,
        height: 1.3,
        letterSpacing: -1,
        fontWeight: FontWeight.w800,
      ),
    );
    final body = Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        15,
        mascot ? (narrow ? 98 : 116) : 16,
        16,
      ),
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
                // 우진이 옆에서는 낱말이 잘려 줄이 바뀌지 않게 글자를 줄인다.
                child: mascot
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: title,
                      )
                    : title,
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
          if (progress case final value?) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: value.clamp(0.0, 1.0),
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
              color: UiColors.yellow.color,
              backgroundColor: field.edge,
            ),
          ],
          if (button != null && buttonBelow) ...[
            const SizedBox(height: 12),
            loading || mascot
                ? button
                : SizedBox(width: double.infinity, child: button),
          ],
        ],
      ),
    );
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: thickBox(field, radius: 20, depth: 5),
      child: mascot
          ? Stack(
              children: [
                Positioned(
                  right: narrow ? 10 : 14,
                  top: 16,
                  child: MascotFigure(height: narrow ? 124 : 142),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 128),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    heightFactor: 1,
                    child: body,
                  ),
                ),
              ],
            )
          : body,
    );
  }
}
