import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';

/// 네 탭 화면 아래에 붙은 흰색 탭 바. 홈 / 시간표 / 일정 / 전체 순서로 보인다. 탭을 눌렀을 때 어디로 이동할지는 [onTap]이 탭 번호로 받아
/// 처리한다. 번호는 보이는 자리와 상관없이 탭마다 고정이다(0 시간표, 1 전체,
/// 2 홈, 3 일정). 여러 화면이 이 번호로 탭을 구분한다.
///
/// 예전의 모아보기(1)와 MY(4)는 전체(1) 하나로 합쳤다(2026-12-28).
/// 아이콘은 Material Symbols Rounded이고, 선택된 탭은 안이 채워진 것을 쓴다.
class HomeBottomNav extends StatelessWidget {
  const HomeBottomNav({super.key, required this.selectedIndex, this.onTap});

  /// 지금 선택된 탭 번호.
  final int selectedIndex;
  final ValueChanged<int>? onTap;

  // 보이는 순서대로 나열한다. index는 [selectedIndex]·[onTap]이 쓰는 탭 번호.
  static const _items = [
    (
      index: 2,
      asset: 'assets/icons/home_outline.svg',
      selectedAsset: 'assets/icons/home.svg',
      label: '홈',
    ),
    (
      index: 0,
      asset: 'assets/icons/view_week_outline.svg',
      selectedAsset: 'assets/icons/view_week.svg',
      label: '시간표',
    ),
    (
      index: 3,
      asset: 'assets/icons/event_outline.svg',
      selectedAsset: 'assets/icons/event.svg',
      label: '일정',
    ),
    (
      index: 1,
      asset: 'assets/icons/menu.svg',
      selectedAsset: 'assets/icons/menu.svg',
      label: '전체',
    ),
  ];

  /// 버튼을 모아 둘 최대 폭. 아이폰 세로 화면에서는 바가 이보다 좁아 아무것도
  /// 바뀌지 않고, 넓은 화면에서는 버튼 사이가 너무 벌어지지 않는다.
  static const double _maxButtonsWidth = 560;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(
        color: UiColors.card,
        border: Border(top: BorderSide(color: UiColors.line)),
      ),
      child: SizedBox(
        height: 58 + extraTextHeight(context, 15),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxButtonsWidth),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in _items)
                  Expanded(
                    child: _NavItem(
                      asset: item.index == selectedIndex
                          ? item.selectedAsset
                          : item.asset,
                      label: item.label,
                      selected: item.index == selectedIndex,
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
    required this.onTap,
  });

  final String asset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? UiColors.green : UiColors.navOff;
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
                width: 24,
                height: 24,
                colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  height: 1.3,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
