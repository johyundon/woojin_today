import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/ui_colors.dart';
import '../utils/text_scale.dart';
import 'pressable.dart';

/// 안쪽 화면의 옅은 바탕에 놓는 흰 카드. 그림자나 테두리 없이 바탕색 차이로만 구분한다.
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
  borderRadius: BorderRadius.circular(24),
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

/// 눌러서 들어간 화면의 틀. [field]를 주면 맨 위를 그 색으로 칠하고 내용이 그
/// 위에서 시작한다. 밝은 바탕이라 상태 표시줄 글자는 어둡게 한다.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.resizeToAvoidBottomInset,
    this.field,
    this.fieldHeight = 116,
  });

  final Widget body;

  /// 화면 위쪽에 칠할 색. 없으면 바탕색만 깐다.
  final UiField? field;

  /// 상태 표시줄 아래로 색을 칠할 높이. 큰 제목이 색 끝에 걸치지 않게 화면마다
  /// 맞춘다. 휴대폰 글자를 키우면 같이 늘어난다.
  final double fieldHeight;
  final bool? resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final field = this.field;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: UiColors.background,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        body: field == null
            ? SizedBox.expand(child: body)
            : Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height:
                        MediaQuery.paddingOf(context).top +
                        fieldHeight +
                        extraTextHeight(context, fieldHeight * 0.6),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: field.color,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(34),
                        ),
                      ),
                    ),
                  ),
                  body,
                ],
              ),
      ),
    );
  }
}
