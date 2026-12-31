import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';

/// 하단 탭 번호. 보이는 자리와 상관없이 탭마다 고정이라, 여러 화면이 이 번호로
/// 탭을 구분한다.
abstract final class HomeTab {
  static const int timetable = 0;
  static const int me = 1;
  static const int today = 2;
  static const int todo = 3;
  static const int cafeteria = 4;
}

/// 다섯 탭 화면 아래의 탭 바. 홈 / 시간표 / 학식 / 일정 / 전체 순서로 보인다.
/// 탭을 눌렀을 때 어디로 이동할지는 [onTap]이 [HomeTab] 번호로 받아 처리한다.
///
/// 아이콘은 Material Symbols Rounded이고, 선택된 탭은 안이 채워진 것을 검게
/// 보여 준다(메뉴 아이콘은 한 가지뿐이다).
class HomeBottomNav extends StatelessWidget {
  const HomeBottomNav({
    super.key,
    required this.selectedIndex,
    this.onTap,
    this.background,
  });

  /// 지금 선택된 탭 번호.
  final int selectedIndex;
  final ValueChanged<int>? onTap;

  /// 홈처럼 짙은 그림 아래에 놓을 때의 바탕색. 이때 글자는 희게 바뀐다.
  final Color? background;

  // 보이는 순서대로 나열한다.
  static const _items = [
    (index: HomeTab.today, icon: 'home', label: '홈'),
    (index: HomeTab.timetable, icon: 'view_week', label: '시간표'),
    (index: HomeTab.cafeteria, icon: 'restaurant', label: '학식'),
    (index: HomeTab.todo, icon: 'calendar_month', label: '일정'),
    (index: HomeTab.me, icon: 'menu', label: '전체'),
  ];

  /// 버튼을 모아 둘 최대 폭. 아이폰 세로 화면에서는 바가 이보다 좁아 아무것도
  /// 바뀌지 않고, 넓은 화면에서는 버튼 사이가 너무 벌어지지 않는다.
  static const double _maxButtonsWidth = 560;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      decoration: background != null
          ? BoxDecoration(color: background)
          : const BoxDecoration(
              color: UiColors.page,
              border: Border(top: BorderSide(color: UiColors.line, width: 1.5)),
            ),
      child: SizedBox(
        height: 64 + extraTextHeight(context, 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxButtonsWidth),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in _items)
                  Expanded(
                    child: _NavItem(
                      asset: item.index == selectedIndex || item.icon == 'menu'
                          ? 'assets/icons/${item.icon}.svg'
                          : 'assets/icons/${item.icon}_outline.svg',
                      label: item.label,
                      selected: item.index == selectedIndex,
                      dark: background != null,
                      onTap: () => onTap?.call(item.index),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.asset,
    required this.label,
    required this.selected,
    required this.dark,
    required this.onTap,
  });

  final String asset;
  final String label;

  final bool selected;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = dark
        ? Colors.white.withValues(alpha: selected ? 1 : 0.68)
        : selected
        ? UiColors.ink
        : UiColors.navOff;
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable.icon(
        onTap: onTap,
        child: Container(
          // 아이콘과 글자 사이 빈 곳도 눌리게 투명 바탕을 깐다.
          color: Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset(
                asset,
                width: 26,
                height: 26,
                colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: ink,
                  fontSize: 12,
                  height: 1.3,
                  letterSpacing: -0.2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
