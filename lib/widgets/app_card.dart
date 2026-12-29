import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/ui_colors.dart';
import 'pressable.dart';

/// 흰 카드. 테두리를 두르고 아래쪽을 두껍게 해 도톰해 보인다.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: appCardBox(),
      child: child,
    );
  }
}

/// [AppCard]의 모양만 필요할 때 쓰는 바탕(크기를 직접 정하는 카드용).
BoxDecoration appCardBox() => BoxDecoration(
  color: UiColors.card,
  borderRadius: BorderRadius.circular(20),
  border: const Border(
    top: BorderSide(color: UiColors.outline, width: 2),
    left: BorderSide(color: UiColors.outline, width: 2),
    right: BorderSide(color: UiColors.outline, width: 2),
    bottom: BorderSide(color: UiColors.outline, width: 5),
  ),
);

/// 색 버튼과 색 칸의 바탕. 아래쪽 [depth]만큼을 진한 색으로 칠해 도톰해 보인다.
BoxDecoration thickBox(UiField field, {double radius = 14, double depth = 4}) =>
    BoxDecoration(
      color: field.color,
      borderRadius: BorderRadius.circular(radius),
      border: Border(
        bottom: BorderSide(color: field.edge, width: depth),
      ),
    );

/// 고르지 않은 버튼의 바탕. [thickBox]와 나란히 놓아도 높이가 같다.
BoxDecoration thickOutlineBox({double radius = 14}) => BoxDecoration(
  color: UiColors.card,
  borderRadius: BorderRadius.circular(radius),
  border: const Border(
    top: BorderSide(color: UiColors.outline, width: 2),
    left: BorderSide(color: UiColors.outline, width: 2),
    right: BorderSide(color: UiColors.outline, width: 2),
    bottom: BorderSide(color: UiColors.outline, width: 4),
  ),
);

/// 탭 화면 맨 위의 제목 글자("이번 주 수업", "이번 달 챙길 것").
const TextStyle tabTitleStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 27,
  height: 1.28,
  fontWeight: FontWeight.w800,
  letterSpacing: -1.2,
);

/// 카드 안의 제목 글자("곧 챙길 것", "다가오는 일정").
const TextStyle cardTitleStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 19,
  height: 1.35,
  fontWeight: FontWeight.w800,
  letterSpacing: -0.7,
);

/// 카드 안 한 줄의 이름과 그 아래 설명.
const TextStyle rowTitleStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 16,
  height: 1.35,
  fontWeight: FontWeight.w700,
  letterSpacing: -0.3,
);
const TextStyle rowSubStyle = TextStyle(
  color: UiColors.sub,
  fontSize: 14,
  height: 1.4,
  fontWeight: FontWeight.w500,
  letterSpacing: -0.1,
);

/// "D-2" 같은 작은 표시. [due]면 빨강(가장 가까운 일정), 아니면 회색.
class DdayTag extends StatelessWidget {
  const DdayTag({super.key, required this.label, this.due = false});

  final String label;
  final bool due;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: due ? UiColors.dueSoft : UiColors.chip,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          color: due ? UiColors.dueText : UiColors.sub,
          fontSize: 13,
          height: 1.3,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 화면 맨 위 줄의 아이콘 버튼(뒤로가기, 닫기 등). 누르기 쉬운 44×44.
class AppBarButton extends StatelessWidget {
  const AppBarButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.chevron_left_rounded,
  });

  /// 화면을 읽어 주는 기능이 말할 이름.
  final String label;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Pressable.icon(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        color: Colors.transparent,
        child: Icon(
          icon,
          size: icon == Icons.close_rounded ? 24 : 30,
          color: UiColors.ink,
          semanticLabel: label,
        ),
      ),
    );
  }
}

/// 눌러서 들어간 화면의 맨 위 줄: 뒤로가기, 제목, 오른쪽 버튼들.
class AppPageBar extends StatelessWidget {
  const AppPageBar({
    super.key,
    required this.title,
    this.trailing,
    this.icon = Icons.chevron_left_rounded,
    this.onBack,
  });

  /// 비워 두면 제목 없이 버튼만 보인다(아래에 큰 제목이 따로 있는 화면).
  final String title;
  final Widget? trailing;

  /// 닫는 화면이면 [Icons.close_rounded].
  final IconData icon;

  /// 없으면 이 화면을 닫는다.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 6),
      child: Row(
        children: [
          AppBarButton(
            icon: icon,
            label: icon == Icons.close_rounded ? '닫기' : '뒤로',
            onTap: onBack ?? () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: pageTitleStyle,
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

/// [AppPageBar]의 제목 글자.
const TextStyle pageTitleStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 20,
  height: 1.3,
  fontWeight: FontWeight.w800,
  letterSpacing: -0.7,
);

/// 뒤로가기 줄 아래에 크게 쓰는 문장("졸업까지 19학점 남았어요").
const TextStyle headlineStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 27,
  height: 1.3,
  fontWeight: FontWeight.w800,
  letterSpacing: -1.2,
);

/// 눌러서 들어간 화면의 틀. 흰 바탕이라 상태 표시줄 글자는 어둡게 한다.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.resizeToAvoidBottomInset,
  });

  final Widget body;
  final bool? resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: UiColors.background,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        body: SizedBox.expand(child: body),
      ),
    );
  }
}

/// 흰 화면에 놓는 입력칸의 바탕. 쓰는 중이면 파란 테두리를 두른다.
BoxDecoration fieldBox({bool focused = false, double radius = 14}) =>
    BoxDecoration(
      color: UiColors.card,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: focused ? UiColors.blue : UiColors.outline,
        width: 2,
      ),
    );

/// 색 버튼의 모양. 아래쪽 4만큼을 어둡게 칠해 [thickBox]처럼 도톰해 보인다.
class ThickButtonShape extends RoundedRectangleBorder {
  const ThickButtonShape({super.side, super.borderRadius});

  static const double _depth = 4;

  @override
  ThickButtonShape copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
  }) => ThickButtonShape(
    side: side ?? this.side,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final outer = getOuterPath(rect, textDirection: textDirection);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        outer,
        outer.shift(const Offset(0, -_depth)),
      ),
      Paint()..color = const Color(0x4D000000),
    );
    super.paint(canvas, rect, textDirection: textDirection);
  }
}
