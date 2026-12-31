import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';

/// 홈 위쪽에서 옆으로 넘겨 보는 카드들. 높이는 가장 긴 카드에 맞춘다.
class HomeCardRow extends StatelessWidget {
  const HomeCardRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            child,
          ],
        ],
      ),
    ),
  );
}

/// [HomeCardRow]의 카드 하나. [top]은 위에, [bottom]은 아래에 붙는다.
class HomeCard extends StatelessWidget {
  const HomeCard({
    super.key,
    required this.top,
    this.bottom,
    this.onTap,
    this.large = false,
    this.dark = false,
    this.behind,
  });

  final Widget top;
  final Widget? bottom;
  final VoidCallback? onTap;

  /// 지금 가장 중요한 카드인지. 다음 카드가 살짝 보일 만큼 넓게 그린다.
  final bool large;
  final bool dark;

  /// 글자 뒤 오른쪽 아래에 두는 그림.
  final Widget? behind;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).width;
    final growth = textGrowth(context);
    final width = large
        ? math.min((screen * 0.65).clamp(250.0, 340.0) * growth, screen - 60)
        : math.min(160.0 * growth, screen * 0.6);
    final card = Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 148),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: dark ? UiColors.ink : UiColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: dark ? UiColors.ink : UiColors.outline,
          width: 1.5,
        ),
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          if (behind case final picture?)
            Positioned(right: 6, bottom: -12, child: picture),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [top, if (bottom case final below?) below],
            ),
          ),
        ],
      ),
    );
    final tap = onTap;
    return tap == null
        ? card
        : Pressable(onTap: tap, pressedScale: 0.98, child: card);
  }
}

/// 카드 맨 위의 작은 글자("20분 뒤 시작").
const TextStyle homeTagStyle = TextStyle(
  color: UiColors.dueSoft,
  fontSize: 14,
  height: 1.4,
  letterSpacing: -0.3,
  fontWeight: FontWeight.w800,
);

/// 큰 카드와 작은 카드의 이름.
const TextStyle homeCardTitleStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 20,
  height: 1.35,
  letterSpacing: -0.8,
  fontWeight: FontWeight.w800,
);
const TextStyle homeSmallTitleStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 16.5,
  height: 1.35,
  letterSpacing: -0.6,
  fontWeight: FontWeight.w800,
);
const TextStyle homeSubStyle = TextStyle(
  color: UiColors.sub,
  fontSize: 14.5,
  height: 1.4,
  letterSpacing: -0.3,
  fontWeight: FontWeight.w600,
);
